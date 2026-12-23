import TopBarKit
import TopBarKitBuiltins

struct VolumeItem: BarContent {
    @State private var volume = Volume()

    var body: some BarContent {
        HBox {
            Item(symbol: symbolName)
            if volume.isMuted {
                Gap(4)
                Item("Muted")
            } else if volume.isVolumeSupported {
                Gap(4)
                Item(percent(volume.level))
            }
        }
        .popup {
            VolumePopup(volume: volume)
                .padding(10)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
        }
    }

    private var symbolName: String {
        if volume.isMuted {
            return "speaker.slash.fill"
        }
        guard volume.isVolumeSupported else {
            return "speaker.wave.2.fill"
        }
        let roundedPercent = Int((volume.level * 100).rounded())
        switch roundedPercent {
        case 0: return "speaker.slash.fill"
        case 1..<33: return "speaker.wave.1.fill"
        case 33..<66: return "speaker.wave.2.fill"
        default: return "speaker.wave.3.fill"
        }
    }
}

private struct VolumePopup: PopupContent {
    @Bindable var volume: Volume

    var body: some PopupContent {
        Item(volume.deviceName ?? "Output").font(.headline)
        Gap(8)
        if volume.isVolumeSupported {
            HBox {
                if volume.isMuteSupported {
                    Item(symbol: volume.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .onClick { volume.toggleMute() }
                    Gap(8)
                }
                Slider(value: $volume.level)
                    .trackStyle(.white.opacity(0.25))
                    .fillStyle(.white)
                    .trackHeight(6)
                    .knob(diameter: 12)
                    .knobStyle(.white)
                    .width(150)
                Gap(8)
                Item(percent(volume.level))
                    .width(42, alignment: .right)
            }
        } else if volume.isMuteSupported {
            Item(volume.isMuted ? "Unmute" : "Mute")
                .onClick { volume.toggleMute() }
        } else {
            Item("Volume control unavailable")
        }
    }
}
