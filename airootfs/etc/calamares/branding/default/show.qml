/* Simon Linux – installer slideshow (Calamares slideshowAPI 2)
 * SPDX-License-Identifier: GPL-3.0-or-later
 * Slides change every 9 seconds; click or use arrow keys to change manually.
 */
import QtQuick
import calamares.slideshow 1.0

Presentation {
    id: presentation

    // Slow, readable pace (was 1000 ms in the upstream example).
    readonly property int slideInterval: 9000

    function nextSlide() {
        presentation.goToNextSlide();   // loopSlides is true: wraps to the first slide
    }

    Timer {
        id: advanceTimer
        interval: presentation.slideInterval
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.nextSlide()
    }

    // One reusable slide layout: dark card, red dot, title, text, dot strip.
    component SimonSlide: Slide {
        id: s
        property string kicker: ""
        property string heading: ""
        property string body: ""

        Rectangle {
            anchors.fill: parent
            color: "#111214"
            opacity: s.visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }

            Rectangle {   // accent dot
                width: 14; height: 14; radius: 7; color: "#d71921"
                anchors { top: parent.top; right: parent.right; margins: 28 }
            }

            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 44 }
                spacing: 14
                Text {
                    text: s.kicker.toUpperCase()
                    color: "#9aa0a6"; font.pixelSize: 15; font.letterSpacing: 4
                }
                Text {
                    text: s.heading
                    color: "#ffffff"; font.pixelSize: 34; font.bold: true
                    width: parent.width; wrapMode: Text.WordWrap
                }
                Text {
                    text: s.body
                    color: "#c9cdd2"; font.pixelSize: 17; lineHeight: 1.25
                    width: parent.width; wrapMode: Text.WordWrap
                    textFormat: Text.StyledText
                }
            }

            Row {         // Nothing-style dot strip
                anchors { left: parent.left; bottom: parent.bottom; margins: 30 }
                spacing: 9
                Repeater {
                    model: 28
                    Rectangle {
                        required property int index
                        width: 6; height: 6; radius: 3; color: "#ffffff"
                        opacity: 0.55 * (1 - index / 28) + 0.05
                    }
                }
            }
        }
    }

    SimonSlide {
        kicker: "Simon Linux"
        heading: "Sit back – your new system is being installed."
        body: "This takes a few minutes. Everything you picked is being copied and set up, "
            + "and the newest updates are installed right at the end."
    }
    SimonSlide {
        kicker: "Gaming"
        heading: "Ready to play out of the box."
        body: "Steam, Proton and Wine run with tuned settings: <b>ntsync</b> for faster Windows games, "
            + "a raised memory-map limit, and <b>ProtonUp-Qt</b> to install GE-Proton with one click."
    }
    SimonSlide {
        kicker: "Hardware"
        heading: "Your hardware is detected automatically."
        body: "The installer picks the right graphics drivers (AMD, Intel or NVIDIA) and CPU microcode for you. "
            + "Hybrid laptops get <b>prime-run</b>. Details: <i>/var/log/simon-hwdetect.log</i>"
    }
    SimonSlide {
        kicker: "Desktop"
        heading: "Your desktop, your way."
        body: "Plasma comes with the Simon Linux look and Windows-like touchpad gestures: "
            + "three fingers up for the overview, down for the desktop, sideways to switch apps."
    }
    SimonSlide {
        kicker: "Performance"
        heading: "Fast and light."
        body: "Swap lives in compressed RAM (<b>zram</b>) instead of a slow swap partition, "
            + "and the system boots straight into a clean, up-to-date Arch base."
    }
    SimonSlide {
        kicker: "Software"
        heading: "Thousands of apps, one command away."
        body: "Install anything with <b>pacman</b> or <b>Flatpak</b>. Keep everything current with "
            + "<b>sudo pacman -Syu</b> – Simon Linux is rolling, so there are no big upgrades ever."
    }
    SimonSlide {
        kicker: "Almost done"
        heading: "Remove the installation medium after the restart."
        body: "Then log in with the user you just created. Help for everything lives in the "
            + "<b>Arch Wiki</b> – wiki.archlinux.org"
    }

    function onActivate() { presentation.currentSlide = 0; }
    function onLeave() { }
}
