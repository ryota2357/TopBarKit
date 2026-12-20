import TopBarKit

struct MetricRow: PopupContent {
    let label: String
    let value: String

    var body: some PopupContent {
        HBox {
            Item(label).width(84, alignment: .left)
            Gap(8)
            Item(value)
        }
    }
}

func percent(_ value: Double) -> String {
    value.formatted(.percent.precision(.fractionLength(0)))
}

func bytes(_ value: Int64) -> String {
    value.formatted(.byteCount(style: .memory))
}
