// One page. The sky, the temperature large, what it feels like and where,
// the next day's temperature as a curve with its chance of rain, then
// humidity, wind and rain as tiles, then each day's low and high drawn as a
// range on the week's one scale. Then Refresh and the units. Self-contained: only needs the Weather singleton.

import QtQuick
import Quickshell
import "../services"
import "../controls"

FlyoutPanel {
    id: weatherFlyout
    flyout: "weather"
    menuWidth: Theme.flyoutMenuWidth

    FlyoutHeading {
        text: "WEATHER"
        hints: Weather.updated ? ["Updated " + Qt.formatTime(Weather.updated, Theme.timeFormat)] : []
    }

    // now, large: the sky, the temperature, and what it's like
    Item {
        width: parent.width
        implicitHeight: Math.max(bigTemp.implicitHeight, nowText.implicitHeight)

        Text {
            id: bigIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Weather.iconFor(Weather.code, Weather.isNight)
            color: Theme.textStrong
            font.family: Theme.fontIcon
            font.pixelSize: Theme.fontHero
        }
        Text {
            id: bigTemp
            anchors.left: bigIcon.right
            anchors.leftMargin: Theme.spaceL
            anchors.verticalCenter: parent.verticalCenter
            text: Weather.temp(Weather.tempF, Weather.tempC)
            color: Theme.textStrong
            font.family: Theme.textFont(QsWindow.window)
            font.weight: Theme.strongWeight(QsWindow.window)
            font.pixelSize: Theme.fontHero
        }
        Column {
            id: nowText
            anchors.left: bigTemp.right
            anchors.leftMargin: Theme.spaceXl
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: Weather.condition
                color: Theme.textStrong
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontBody
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "Feels " + Weather.temp(Weather.feelsF, Weather.feelsC)
                color: Theme.subtext
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontSmall
            }
            Text {
                width: parent.width
                visible: Weather.area !== ""
                elide: Text.ElideRight
                text: Weather.area
                color: Theme.subtext
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontSmall
            }
        }
    }

    // the next day's temperature and rain
    WeatherCurve {
        visible: slots.length > 1
        graphHeight: Theme.row(84)
    }

    FlyoutDivider {}

    TileGrid {
        columns: 3
        FlyoutTile { width: parent.cell; glyph: "󰖎"; title: Weather.humidity + "%"; caption: "Humidity" }
        FlyoutTile {
            width: parent.cell
            glyph: "󰖝"
            title: Weather.ready ? (Weather.metric ? Weather.windKmph + " km/h" : Weather.windMph + " mph") : ""
            caption: "Wind " + Weather.windDir
        }
        FlyoutTile { width: parent.cell; glyph: "󰖗"; title: Weather.rainChance + "%"; caption: "Rain today" }
    }

    // --- Week: each day's range on the week's scale ---

    FlyoutDivider {}

    // the week's coldest and warmest, in the units shown
    readonly property real weekLo: Weather.forecast.reduce((m, d) => Math.min(m, Weather.metric ? d.loC : d.loF), Infinity)
    readonly property real weekHi: Weather.forecast.reduce((m, d) => Math.max(m, Weather.metric ? d.hiC : d.hiF), -Infinity)

    // hi and lo each get a column as wide as the widest reading, so the
    // figures line up down the list whatever their digit count
    TextMetrics {
        id: tempMetrics
        font.family: Theme.fontText
        font.weight: Theme.weightBody
        font.pixelSize: Theme.fontBody
        text: "-00°"
    }

    Repeater {
        model: Weather.forecast

        Item {
            required property var modelData
            required property int index
            width: parent ? parent.width : 0
            height: Theme.rowHeight

            Text {
                id: day
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.fit(48)
                text: index === 0 ? "Today"
                    : Qt.formatDate(new Date(modelData.date + "T12:00:00"), "ddd")
                color: Theme.text
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontBody
            }

            // fixed-width cell, as in FlyoutAction: glyph advances vary
            Item {
                anchors.left: day.right
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.iconCell
                height: parent.height

                Text {
                    anchors.centerIn: parent
                    text: Weather.iconFor(modelData.code, false)
                    color: Theme.text
                    font.family: Theme.fontIcon
                    font.pixelSize: Theme.fontIconSize
                }
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: Theme.fit(48) + Theme.iconCell + Theme.spaceL
                anchors.verticalCenter: parent.verticalCenter
                visible: modelData.rain >= 20
                text: modelData.rain + "%"
                color: Theme.subtext
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontSmall
            }

            Text {
                id: lo
                anchors.right: range.left
                anchors.rightMargin: Theme.spaceS
                anchors.verticalCenter: parent.verticalCenter
                width: Math.ceil(tempMetrics.advanceWidth)
                horizontalAlignment: Text.AlignRight
                text: Weather.temp(modelData.loF, modelData.loC)
                color: Theme.subtext
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontBody
            }

            // low to high, placed on the week's coldest-to-warmest track
            Rectangle {
                id: range
                readonly property real span: Math.max(1, weatherFlyout.weekHi - weatherFlyout.weekLo)
                readonly property real lo: Weather.metric ? modelData.loC : modelData.loF
                readonly property real hi: Weather.metric ? modelData.hiC : modelData.hiF
                anchors.right: hi.left
                anchors.rightMargin: Theme.spaceS
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.fit(70)
                height: Theme.fit(5)
                radius: height / 2
                color: Theme.meterTrack

                Rectangle {
                    x: parent.width * (range.lo - weatherFlyout.weekLo) / range.span
                    width: Math.max(parent.height, parent.width * (range.hi - range.lo) / range.span)
                    height: parent.height
                    radius: parent.radius
                    color: Theme.meterFill
                }
            }

            Text {
                id: hi
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.ceil(tempMetrics.advanceWidth)
                horizontalAlignment: Text.AlignRight
                text: Weather.temp(modelData.hiF, modelData.hiC)
                color: Theme.textStrong
                font.family: Theme.textFont(QsWindow.window)
                font.weight: Theme.bodyWeight(QsWindow.window)
                font.pixelSize: Theme.fontBody
            }
        }
    }

    FlyoutDivider {}

    FlyoutChipLine {
        chips: [
            { icon: "󰑓", spinning: Weather.fetching, act: "refresh",
              text: Weather.fetching ? "Refreshing…" : Weather.failed ? "Try again" : "Refresh" },
            { icon: "󰔄", act: "units", text: Weather.metric ? "Show °F" : "Show °C" }
        ]
        onPicked: act => {
            if (act === "refresh") Weather.refresh()
            else Settings.setWeatherUnits(Weather.metric ? "F" : "C")
        }
    }
}
