#if os(macOS) && LIFE_LAB
import SwiftUI

// A separate Mac target. Both the app bundle and the record folder are isolated.
@MainActor final class LabSession: ObservableObject {
    @Published private(set) var store: Store
    let root: URL

    init(root: URL = URL.applicationSupportDirectory.appendingPathComponent("LifeLab061",isDirectory:true),
         personal: Bool = UserDefaults.standard.bool(forKey:SpaceSelection.key)) {
        self.root = root
        store = Self.load(root,personal)
    }

    private static func load(_ root:URL,_ personal:Bool) -> Store {
        let existed=(1...3).contains { version in
            FileManager.default.fileExists(atPath:root.appendingPathComponent("preview-v\(version).json").path)
        }
        let s = Store(testFolder:root,personal:personal)
        guard !existed,!s.storageFailed,!personal,s.url != nil else { return s }
        // Three completed visits. An unrelated purchase on the same day must stay out.
        var demo = s.book
        for (days,title,english,place,amount,tag) in [
            (-2,"晚饭","Dinner","Udon",8400,"餐饮"),
            (-50,"咖啡","Coffee","Udon",2500,"餐饮"),
            (-107,"旅行","Trip","Kyoto",42000,"旅行")
        ] {
            let day=shiftDay(s.now,days)
            let visit=Item(kind:.people,text:title,english:english,date:day,person:"Lin",stage:2,file:Detail(desk:"visit",place:place))
            var bill=Item(kind:.expense,text:title,english:english,date:day,person:days == -50 ? "":"Lin",cents:amount,file:Detail(desk:"expense",tag:tag))
            bill.tied=[visit.id]
            demo.entries += [visit,bill]
        }
        demo.entries.append(Item(kind:.expense,text:"笔记本",english:"Notebook",date:shiftDay(s.now,-2),cents:3100,file:Detail(desk:"expense",tag:"购物")))
        s.book=demo
        return s
    }

    func open(_ personal:Bool) {
        store.leaveSpace()
        store = Self.load(root,personal)
    }

}

#if !LAB_VERIFY
@main struct MacLab: App {
    @NSApplicationDelegateAdaptor(Shutdown.self) var delegate
    @StateObject private var session=LabSession()
    @State private var showConnection=CommandLine.arguments.contains("--connect")
    @AppStorage(SpaceSelection.key) var personal=false

    init() {
        UserDefaults.standard.register(defaults:[SpaceSelection.key:false])
    }
    var body: some Scene {
        Window("Life Lab",id:"lab") {
            LabPage(session:session,store:session.store)
                .id(ObjectIdentifier(session.store))
                .sheet(isPresented:$showConnection){ MasterConnection().environmentObject(session.store) }
                .onChange(of:personal) { _,flag in session.open(flag) }
                .frame(minWidth:340,idealWidth:393,maxWidth:500,minHeight:550,idealHeight:790)
        }
        .defaultSize(width:393,height:790)
        .windowResizability(.contentSize)
        .commands {
            CommandMenu(session.store.en ? "Model":"模型") {
                Button("DeepSeek…"){showConnection=true}.keyboardShortcut(",",modifiers:[.command,.shift])
            }
        }
    }
}

private struct LabPage:View {
    @ObservedObject var session:LabSession
    @ObservedObject var store:Store
    var body: some View {
        Group {
            if store.storageFailed {
                VStack(spacing:16) {
                    Text(store.error ?? store.tr("无法读取测试记录","Couldn’t read test records"))
                    Button(store.tr("重试","Retry")) {session.open(store.personal)}
                }.padding()
            } else {
                Dashboard().environmentObject(store)
                    .onChange(of:store.eraseReport){_,note in
                        guard let note else{return}
                        session.open(store.personal)
                        session.store.error=note
                    }
            }
        }.navigationTitle("Life Lab 0.6.1 R5    " + (store.remoteEnabled ? (store.studio.useProChat==true ? "DeepSeek Pro":"DeepSeek Flash"):store.tr("本地","Local")))
    }
}
#endif
#endif
