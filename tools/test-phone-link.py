#!/usr/bin/env python3
"""Phone clipboard streaming handles the advertised clipboard size cap."""
import asyncio
import importlib.util
from pathlib import Path
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, Mock, patch

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('phone_link', ROOT / 'dotfiles/quickshell/.config/quickshell/scripts/phone-link.py')
phone = importlib.util.module_from_spec(spec)
spec.loader.exec_module(phone)


class ClipboardTests(unittest.IsolatedAsyncioTestCase):
    async def test_large_clipboard_does_not_stop_watcher(self):
        daemon = phone.Daemon.__new__(phone.Daemon)
        daemon.clip_last = ''
        daemon.clip_time = 0
        sent = []
        daemon.paired = {'phone': {}}
        daemon.links = {'phone': SimpleNamespace(send=lambda kind, body: sent.append(body['content']))}
        create = asyncio.create_subprocess_exec
        processes = []

        async def source(*args, **kwargs):
            proc = await create(sys.executable, '-c',
                'import base64\nfor text in (b"initial", b"x" * (1 << 20), b"after"):\n'
                ' print(base64.b64encode(text).decode(), flush=True)', **kwargs)
            processes.append(proc)
            return proc

        with patch.object(phone.asyncio, 'create_subprocess_exec', side_effect=source):
            try:
                await asyncio.wait_for(daemon.watch_clipboard(), 5)
            finally:
                for proc in processes:
                    await proc.wait()
        self.assertEqual(sent, ['x' * (1 << 20), 'after'])


    async def test_a_cut_clipboard_from_the_phone_is_not_sent_back(self):
        daemon = phone.Daemon.__new__(phone.Daemon)
        daemon.clip_last = 'x' * (phone.CLIP_MAX + 5)
        daemon.clip_time = 0
        sent = []
        daemon.paired = {'phone': {}}
        daemon.links = {'phone': SimpleNamespace(send=lambda kind, body: sent.append(body['content']))}
        create = asyncio.create_subprocess_exec

        async def source(*args, **kwargs):
            return await create(sys.executable, '-c',
                'import base64\nfor text in (b"initial", b"x" * (1 << 20), b"mine"):\n'
                ' print(base64.b64encode(text).decode(), flush=True)', **kwargs)

        with patch.object(phone.asyncio, 'create_subprocess_exec', side_effect=source):
            await asyncio.wait_for(daemon.watch_clipboard(), 5)
        self.assertEqual(sent, ['mine'])


class PairingTests(unittest.IsolatedAsyncioTestCase):
    async def test_another_key_under_the_same_id_takes_over_no_pairing(self):
        ident = {'deviceId': 'a' * 32, 'deviceName': 'Phone', 'protocolVersion': 7}
        for cert, kept in ((b'mine', True), (b'theirs', False)):
            daemon = phone.Daemon.__new__(phone.Daemon)
            daemon.me = SimpleNamespace(id='b' * 32, client_tls=lambda: None)
            daemon.paired, daemon.carried, daemon.kept = {}, {}, {}
            daemon.pairing = {ident['deviceId']: 'requested'}
            daemon.links = {ident['deviceId']: SimpleNamespace(cert=b'mine', close=Mock())}
            daemon.clip_proc = None
            seen = []
            daemon.emit = lambda: seen.append(dict(daemon.pairing))
            hello = phone.encode(phone.packet('kdeconnect.identity', ident))
            reader = SimpleNamespace(readline=AsyncMock(side_effect=[hello, b'']))
            info = {'socket': Mock(), 'peername': ('10.0.0.9', 1),
                    'ssl_object': SimpleNamespace(getpeercert=lambda binary_form: cert)}
            writer = Mock(get_extra_info=info.get)
            with patch.object(phone, 'start_tls', AsyncMock()):
                await daemon.connected(reader, writer)
            self.assertEqual(ident['deviceId'] in seen[0], kept)


class PayloadTests(unittest.IsolatedAsyncioTestCase):
    async def test_failed_payload_closes_connection_and_keeps_existing_file(self):
        daemon = phone.Daemon.__new__(phone.Daemon)
        daemon.me = SimpleNamespace(client_tls=lambda: None)
        link = SimpleNamespace(addr='127.0.0.1')
        packet = {'payloadTransferInfo': {'port': 1234}, 'payloadSize': 10}
        for failure in (OSError('read failed'), asyncio.TimeoutError()):
            reader = SimpleNamespace(read=AsyncMock(side_effect=[b'part', failure]))
            writer = Mock()
            with tempfile.TemporaryDirectory() as directory:
                path = Path(directory) / 'download'
                path.write_bytes(b'existing')
                with patch.object(phone.asyncio, 'open_connection',
                                  AsyncMock(return_value=(reader, writer))):
                    self.assertFalse(await daemon.fetch(link, packet, str(path)))
                writer.close.assert_called_once()
                self.assertEqual(path.read_bytes(), b'existing')
                self.assertFalse(Path(str(path) + '.part').exists())


class SendTests(unittest.IsolatedAsyncioTestCase):
    async def send(self, client):
        daemon = phone.Daemon.__new__(phone.Daemon)
        daemon.me = SimpleNamespace(server_tls=lambda: None)
        tasks = []

        def announce(kind, body, extra):
            tasks.append(asyncio.create_task(client(extra['payloadTransferInfo']['port'])))
        link = SimpleNamespace(addr='127.0.0.1', name='Phone', send=announce)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'file'
            path.write_bytes(b'x' * (8 << 20))
            with patch.object(phone, 'notify') as notify, patch.object(phone, 'TAKE_TIMEOUT', 0.2):
                await daemon.send_file(link, str(path))
        return notify, await tasks[0]

    async def test_transfer_may_outlast_the_wait_for_it_to_start(self):
        async def slow(port):
            reader, writer = await asyncio.open_connection('127.0.0.1', port)
            await asyncio.sleep(0.5)
            data = await reader.read(-1)
            writer.close()
            return len(data)
        notify, size = await self.send(slow)
        notify.assert_not_called()
        self.assertEqual(size, 8 << 20)

    async def test_a_phone_that_never_connects_is_reported(self):
        notify, _ = await self.send(lambda port: asyncio.sleep(0))
        notify.assert_called_once()


if __name__ == '__main__':
    unittest.main()
