import { test } from 'node:test'
import assert from 'node:assert/strict'
import vm from 'node:vm'
import { source, functions } from './qml-harness.mjs'

function settings() {
    const V = vm.createContext({})
    vm.runInContext(source('SettingsValues.js').replace('.pragma library', ''), V)
    const adapter = { ...V.defaults }
    const ctx = functions(source('Settings.qml'), { adapter, Values: V, limits: V.limits,
        density: 'custom', choices: V.choices, hexKeys: [], headingShapes: [], isFinite,
        Looks: { densities: { compact: { spacing: 85, rowScale: 90, barHeight: 28 } } } })
    return { ctx, adapter }
}

test('Settings public setters keep density, schedules, bounds and refusal behavior', () => {
    const { ctx: s, adapter: a } = settings()
    s.set('density', 'compact')
    assert.equal(a.spacing, 85)
    s.setReplaySeconds(900)
    assert.equal(a.replaySeconds, 600)
    s.setUpdateInterval(-2)
    assert.equal(a.updateInterval, 0)
    s.setNotifTimeout('notifTimeoutCritical', 70)
    assert.equal(a.notifTimeoutCritical, 60)
    s.setScheduleTime('nightLightFrom', -30)
    assert.equal(a.nightLightFrom, 1410)
    s.setScheduleTime('nightLightFrom', Infinity)
    assert.equal(a.nightLightFrom, 1410)
    s.set('radius', NaN)
    assert.equal(a.radius, 6)
    s.set('radius', 99)
    assert.equal(a.radius, 14)
    s.set('missing', 1)
    assert.equal(a.missing, undefined)
    s.cycle('missing', 1)
    s.setRecordFolder('recordDir', '/data/Clips/')
    assert.equal(a.recordDir, '/data/Clips')
    s.setRecordFolder('replayDir', 'relative/path')
    assert.equal(a.replayDir, '')
    s.setRecordFolder('vpnServer', '/x')
    assert.equal(a.vpnServer, '')
    s.setRecordFolder('recordDir', '')
    assert.equal(a.recordDir, '')
})

test('Hand edits and imported defaults are normalized before use', () => {
    const { ctx: s, adapter: a } = settings()
    a.radius = 999
    a.notifPositionX = 'invalid'
    a.weekStart = 5
    s.normalizeStored()
    assert.equal(a.radius, 14)
    assert.equal(a.notifPositionX, 'right')
    assert.equal(a.weekStart, 1)
    s.applyValues({ radius: -1, windowScope: 'typo', unknown: true })
    assert.equal(a.radius, 0)
    assert.equal(a.windowScope, 'workspace')
    assert.equal(a.unknown, undefined)
    a.colourMode = 'wallpaper'
    s.applyValues({ seeThrough: 100 })
    assert.equal(a.seeThrough, 100)
    a.seeThrough = 85
    s.applyValues({ seeThrough: 100 })
    assert.equal(a.seeThrough, 85)
})

test('A module layout saved as default belongs to its style, and Reset returns to it', () => {
    const { ctx: s, adapter: a } = settings()
    const text = source('Settings.qml')
    Object.assign(a, { style: 'terminal', barLayout: {}, styleLayouts: {}, layoutDefaults: {}, barHidden: [], centreAnchor: 'clock' })
    const stock = { left: ['menu'], centre: [], right: ['wifi', 'clock'] }
    // the bindings these functions read, as Settings.qml derives them
    const live = () => {
        s.taskbarLayoutOn = true
        s.layoutDefault = a.layoutDefaults[a.style] || null
        const own = s.ownLayout()
        s.styleHidden = own.off || (s.layoutDefault ? s.layoutDefault.hidden : [])
        s.hiddenWidgets = [...s.styleHidden, ...a.barHidden]
        const { left, centre, right } = Object.keys(own).length ? own : stock
        return { left, centre, right }
    }
    s.widgetLayout = live
    const same = (x, y) => assert.deepEqual(JSON.parse(JSON.stringify(x)), y)
    live()
    const mine = { left: ['menu', 'clock'], centre: [], right: ['wifi'] }
    s.setWidgetLayout(mine)
    a.barHidden = ['wifi']
    a.centreAnchor = 'menu'
    live()
    s.saveLayoutDefault()
    same(a.layoutDefaults, { terminal: { ...mine, hidden: ['wifi'], anchor: 'menu' } })
    a.styleLayouts = { ...a.styleLayouts, glass: { left: ['wifi'] } }
    s.setWidgetLayout(stock)
    a.barHidden = ['menu']
    a.centreAnchor = 'clock'
    live()
    s.resetWidgets()
    same(live(), mine)
    same(s.styleHidden, ['wifi'])
    assert.equal(a.centreAnchor, 'menu')
    same(a.styleLayouts, { glass: { left: ['wifi'] } })
    a.style = 'glass'
    same(live().left, ['wifi'])
    a.style = 'terminal'
    live()
    s.forgetLayoutDefault()
    same(a.layoutDefaults, {})
    assert.match(text, /property var layoutDefaults: \(\{\}\)/)
})

test('A setting that changes others puts them back when it is left', () => {
    const { ctx: s, adapter: a } = settings()
    const looks = { dark: { settings: { paletteBar: '', colourGood: '' }, wallpaper: 'night.jpg' },
                    light: { settings: { paletteBar: '', colourGood: '' }, wallpaper: 'day.jpg' } }
    s.Looks = { ...s.Looks, looks: {}, shade: (_, v) => looks[v] }
    s.Styles = { edgeGaps: { full: 0, floating: 10, islands: 10 } }
    s.defaults = { barStyle: 'full', edgeGap: 0, seeThrough: 100 }
    s.seeThroughDefaults = { grayscale: 100, wallpaper: 85 }
    s.plainPieces = { barSeparator: 'line', workspaceStyle: 'numbers' }
    const wall = s.Wallpaper = { current: '/w/mine.jpg', images: ['/w/mine.jpg', '/w/night.jpg', '/w/day.jpg'],
        set(p) { this.current = p }, setNamed(f) { this.current = '/w/' + f } }
    Object.assign(a, { setAside: {}, look: 'x', colourVariant: 'dark', colourMode: 'grayscale', seeThrough: 65,
        barStyle: 'full', edgeGap: 4, plain: false, barSeparator: 'dots', workspaceStyle: 'pills',
        spacing: 77, rowScale: 99, barHeight: 31, paletteBar: '#101010', colourGood: '#00ff00' })
    const before = { ...a }
    const same = () => { for (const k in before) if (k !== 'setAside') assert.equal(a[k], before[k], k) }

    s.set('plain', true)
    assert.equal(a.barSeparator, 'line')
    s.set('plain', true)
    s.set('plain', false)
    same()
    // one changed while it was on stays as changed
    s.set('plain', true)
    a.workspaceStyle = 'dots'
    s.set('plain', false)
    assert.equal(a.workspaceStyle, 'dots')
    a.workspaceStyle = 'pills'

    s.set('barStyle', 'floating')
    assert.equal(a.edgeGap, 10)
    a.edgeGap = 14
    s.set('barStyle', 'full')
    same()
    s.set('barStyle', 'floating')
    assert.equal(a.edgeGap, 14)
    s.set('barStyle', 'full')

    s.set('colourMode', 'wallpaper')
    assert.equal(a.seeThrough, 85)
    s.set('colourMode', 'grayscale')
    same()

    s.set('colourVariant', 'light')
    assert.equal(a.paletteBar, '')
    assert.equal(wall.current, '/w/day.jpg')
    s.set('colourVariant', 'dark')
    same()
    assert.equal(wall.current, '/w/mine.jpg')

    s.density = 'custom'
    s.set('density', 'compact')
    s.density = 'compact'
    s.set('density', 'custom')
    same()
})
