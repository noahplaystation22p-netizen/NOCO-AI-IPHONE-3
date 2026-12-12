import WidgetKit
import SwiftUI

@main
struct TIMEPAYLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        UnlockSessionLiveActivity()
        FreezeAccountLiveActivity()
        WalletBalanceWidget()
    }
}
