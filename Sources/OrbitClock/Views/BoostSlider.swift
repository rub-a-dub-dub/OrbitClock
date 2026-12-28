import SwiftUI

struct BoostSlider: View {
    let title: String
    @Binding var gain: Double

    private var value: String {
        let digits = gain < 10 ? 2 : gain < 100 ? 1 : 0
        return number(gain,gain.rounded()==gain ? 0:digits)+"×"
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.secondary)
                Text(value).foregroundStyle(.mint).monospacedDigit().fontWeight(.semibold)
            }.frame(width:105,alignment:.leading)
            VStack(spacing: 0) {
                Slider(value:Binding(get:{log10(gain)},set:{gain=pow(10.0,$0)}),in:0...3)
                    .tint(.mint)
                    .accessibilityLabel(title)
                    .accessibilityValue(value)
                GeometryReader { g in
                    ForEach(0..<4,id:\.self) { i in
                        Button { gain=pow(10.0,Double(i)) } label: {
                            VStack(spacing:1) {
                                Rectangle().frame(width:1,height:4)
                                Text(["1×","10×","100×","1,000×"][i]).font(.caption2)
                            }.frame(width:50,height:19).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                            .foregroundStyle(abs(log10(gain)-Double(i))<0.001 ? Color.mint:Color.white.opacity(0.82))
                            .position(x:7+(g.size.width-14)*Double(i)/3,y:9.5)
                    }
                }.frame(height:19)
            }.padding(.horizontal,14).frame(minWidth:200,maxWidth:300)
        }
        .help("Display only. Each labeled step multiplies potential by ten. Click a label for an exact value or drag for continuous adjustment.")
    }
}
