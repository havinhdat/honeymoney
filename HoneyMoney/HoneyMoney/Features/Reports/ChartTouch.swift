import Charts
import SwiftUI

enum ChartTouch {
    case tap(CGPoint)
    case hold(CGPoint)

    var location: CGPoint {
        switch self {
        case .tap(let point), .hold(let point): point
        }
    }
}

extension View {
    func onChartTouch(_ action: @escaping (ChartTouch, ChartProxy) -> Void) -> some View {
        chartGesture { proxy in
            SpatialTapGesture()
                .onEnded { action(.tap($0.location), proxy) }
                .simultaneously(
                    with: LongPressGesture(minimumDuration: 0.25)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .onChanged { value in
                            guard case .second(true, let drag?) = value else { return }
                            action(.hold(drag.location), proxy)
                        }
                )
        }
    }
}

func horizontalSwipe(_ move: @escaping (Int) -> Void) -> some Gesture {
    DragGesture(minimumDistance: 30)
        .onEnded { value in
            let width = value.translation.width
            guard abs(width) > 60, abs(width) > abs(value.translation.height) * 2 else { return }
            move(width < 0 ? 1 : -1)
        }
}
