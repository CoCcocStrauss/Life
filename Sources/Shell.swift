import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

extension Color {
    static let ink = Color(white: 0.085)
    static let fog = Color(white: 0.942)
    static let rule = Color(white: 0.87)
    static let sub = Color(white: 0.37)
}
struct Soft: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.contentShape(Rectangle()).opacity(c.isPressed ? 0.58 : 1)
            .scaleEffect(c.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.13), value:c.isPressed)
    }
}
struct Glyph: View {
    var sym: String
    var size: CGFloat
    var weight: Font.Weight
    init(_ sym: String, _ size: CGFloat = 18, _ weight: Font.Weight = .regular) {
        self.sym = sym; self.size = size; self.weight = weight
    }
    var body: some View { Image(systemName:sym).font(.system(size:size,weight:weight)) }
}
struct IconKey: View {
    var symbol: String
    var name: String
    var size: CGFloat
    var perform: () -> Void
    init(_ symbol:String, _ name:String, _ size:CGFloat = 18, perform:@escaping ()->Void){
        self.symbol = symbol; self.name = name; self.size = size; self.perform = perform
    }
    var body: some View {
        Button(action: perform) { Glyph(symbol,size).frame(width:40,height:40) }
            .accessibilityLabel(name)
    }
}
struct Pet: View {
    var body: some View {
        Canvas { c,_ in
            var p = Path()
            p.move(to:CGPoint(x:1,y:12))
            p.addLine(to:CGPoint(x:2,y:3))
            p.addQuadCurve(to: CGPoint(x:4,y:2),control:CGPoint(x:2,y:1))
            p.addLine(to:CGPoint(x:8,y:5))
            p.addQuadCurve(to:CGPoint(x:16,y:5),control:CGPoint(x:12,y:4))
            p.addLine(to:CGPoint(x:20,y:2))
            p.addQuadCurve(to:CGPoint(x:22,y:3),control:CGPoint(x:22,y:1))
            p.addLine(to:CGPoint(x:23,y:12))
            p.addCurve(to:CGPoint(x:1,y:12),control1:CGPoint(x:24,y:25),control2:CGPoint(x:0,y:25))
            c.fill(p,with:.color(.ink))
            for x in [7,15] { c.fill(Path(roundedRect:CGRect(x:x,y:10,width:2,height:4), cornerRadius:1), with:.color(.white)) }
        }.frame(width:24,height:23)
    }
}
struct Dashboard: View {
    @EnvironmentObject var s: Store
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) var reduce
    var labels:[String]{s.tabNames}
    @ViewBuilder var overlayPage:some View{
        if let p=s.panel,p.whole{
            Tray(p:p).id(String(describing:p)).transition(.asymmetric(insertion:.move(edge:.trailing),removal:.opacity))
        }
    }
    private var layout:some View {
        ZStack(alignment:.bottom) {
            VStack(spacing:0) {
                ZStack {
                VStack(spacing:0){
                if s.tab != 2 {ZStack {
                    HStack {
                        if s.tab == 0 {
                            IconKey("clock.arrow.circlepath",s.tr("对话记录","History")) { s.table = Extraction(.chat); s.tab = 3 }
                        }else if s.tab==1 {
                            IconKey("magnifyingglass",s.tr("查找","Find"),17){s.push(.screen(.search))}
                        } else if s.tab == 3 && s.table != nil {
                            IconKey("chevron.left",labels[3],16){s.table=nil}
                        } else if s.tab != 4 {
                            IconKey("chevron.left","Master",16) { s.tab = 0 }
                        }
                        Spacer()
                        if s.tab==1 {
                            IconKey("slider.horizontal.3",s.tr("排列","Arrange"),16){s.panel = .layout(nil)}
                            IconKey("clock.arrow.circlepath",s.tr("最近变化","Changes"),17){s.panel = .screen(.changes)}
                                .overlay(alignment:.topTrailing){if s.hasHint{Capsule().frame(width:8,height:3).offset(x:-2,y:5)}}
                        }
                        if s.tab==3 && s.table==nil{IconKey("calendar",s.tr("本月","This month"),16){s.focusDate=dayStart(s.now);s.atlasMode=0}}
                        if s.tab == 0 {IconKey("calendar",s.tr("每日总览","Daily plan"),17){s.showDay()}}
                        else if s.tab==4 {IconKey("gearshape",s.tr("偏好","Settings"),18){s.panel = .settings}}
                        
                    }
                    if s.tab == 0 {
                        Button { s.panel = .cover } label: {
                            HStack(spacing:6) { Pet(); Text("Master").font(.system(size:16,weight:.semibold)) }
                                .frame(height:42)
                        }.accessibilityLabel(s.tr("Master 封面","Master cover"))
                    } else { Text(s.tab == 3 ? (s.table?.label(s.en) ?? labels[3]) : labels[s.tab]).lineLimit(1).frame(maxWidth:230).font(.system(size:16,weight:.semibold)) }
                }.padding(.horizontal,7).frame(height:46)}
                Group {
                    switch s.tab {
                    case 0: ChatPage()
                    case 1: PortalPage().id(s.topSignal)
                    case 2: FeedPage()
                    case 3: if s.table != nil {ArchivePage()}else{AtlasHome()}
                    default: MePage()
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                }.allowsHitTesting(s.panel==nil).accessibilityHidden(s.panel != nil)
                overlayPage
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                if s.panel==nil{Divider()}
                Dock().zIndex(2)
            }
            if let p=s.panel,!p.whole {
                Color.black.opacity(0.14).ignoresSafeArea().onTapGesture{s.panel=nil}
                Tray(p:p).id(String(describing:p)).transition(.move(edge:.bottom).combined(with:.opacity))
            }
            if !s.toastText.isEmpty {
                HStack(spacing:15){
                    Text(s.toastText).allowsHitTesting(false)
                    if s.undoSaved != nil{Button(s.tr("撤销","Undo")){s.undoNewEntry()}.underline()}
                }.font(.system(size:12.5)).foregroundStyle(Color.white).padding(.horizontal,15).padding(.vertical,10).background(Color.ink,in:Capsule()).padding(.bottom,102)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .font(.system(size:14)).foregroundStyle(Color.ink).buttonStyle(Soft())
        .tint(.ink).preferredColorScheme(.light)
        .animation(reduce || s.book.quiet ? nil:.easeOut(duration:0.18),value:s.panel)
        .onChange(of:s.panel){old,new in
            if new==nil{
                s.quickSource=nil;s.seedPrice="";s.seedTime=""
            }else if old==nil{s.toastText="";s.undoSaved=nil}
            s.refreshUpdates()
        }
    }
    var body:some View {
        layout
        .onAppear{s.refreshUpdates();s.incoming();s.manageModel(s.book.modelOff != true);s.checkIn()}
        .onChange(of:s.tab){_,v in if v==2 {s.refreshEdition()};if v==0 {s.manageModel(s.book.modelOff != true);s.checkIn()}}
        .onReceive(NotificationCenter.default.publisher(for:Notification.Name("LifeIncoming"))){_ in s.incoming()}
        .onChange(of:s.dailyCopy){_,_ in s.refreshDigest()}
        .onChange(of:phase){ _,phase in if phase == .active {s.tick();s.renewRules();s.incoming();s.checkIn();if s.tab==0 {s.manageModel(s.book.modelOff != true)}} else if phase == .background {s.manageModel(false)} }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.didReceiveMemoryWarningNotification)){_ in s.manageModel(false)}
        #endif
        .onReceive(Timer.publish(every:1,on:.main,in:.common).autoconnect()){_ in let prior=s.now;s.tick();if prior != s.now && phase == .active {s.refreshUpdates();s.checkIn()}}
        .alert("Life",isPresented:Binding(get:{s.error != nil},set:{if !$0{s.error=nil}})) {
            Button("OK"){s.error=nil}
        } message:{Text(s.error ?? "")}
    }
}

struct CoverArt: View {
    var style: Int
    var photo: Data? = nil
    var body: some View {
        GeometryReader { geo in
            if style == 3, let photo {
                #if os(macOS)
                if let img = NSImage(data:photo) {
                    Image(nsImage:img).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height).clipped()
                }
                #else
                if let img = UIImage(data:photo) {
                    Image(uiImage:img).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height).clipped()
                }
                #endif
            } else if style != 0 {
                Canvas { ctx, size in
                    let w = size.width, h = size.height
                    if style == 2 {
                        ctx.fill(Path(ellipseIn:CGRect(x:w*0.8-10,y:4,width:20,height:20)),with:.color(.ink))
                    }
                    for i in 0..<(style == 1 ? 18 : 4) {
                        var path = Path()
                        for j in 0...150 {
                            let t = CGFloat(j)/150, n = CGFloat(i)
                            var y = 0.42 + 0.26*sin(t*11 - n*0.071) + 0.2*cos(t*16 + 2.0)
                            y += n*0.033
                            if style == 2 {
                                y = 0.48 + n*0.13 + 0.13*sin(t*10+n*2) + 0.052*cos(t*37+n)
                                y += 0.018*sin(t*230+n*17)
                            }
                            let pt = CGPoint(x:t*w,y:h*y)
                            if j == 0 { path.move(to: pt) } else { path.addLine(to:pt) }
                        }
                        if style == 1 {
                            ctx.stroke(path,with:.color(Color(white:0.52)),lineWidth:0.45)
                        } else {
                            path.addLine(to:CGPoint(x:w,y:h));path.addLine(to:CGPoint(x:0,y:h));path.closeSubpath()
                            ctx.fill(path,with:.color(Color(white:0.92 - Double(i)*0.15)))
                        }
                    }
                }
            }
        }.clipped()
    }
}

#if !CAPTURE && !VERIFY
@main struct LifeDemo: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(Shutdown.self) var delegate
    #endif
    @StateObject var store = Store()
    var body: some Scene {
        #if os(macOS)
        Window("Life 0.5",id:"preview") {
            Dashboard().environmentObject(store)
                .frame(minWidth:340,idealWidth:393,maxWidth:500,minHeight:550,idealHeight:790)
        }.defaultSize(width:393,height:790).windowResizability(.contentSize)
        #else
        WindowGroup {Dashboard().environmentObject(store)}
        #endif
    }
}
#endif


#if os(iOS) && DEBUG
struct LifePreview: PreviewProvider {
    static var previews: some View {
        Dashboard().environmentObject(Store(demo:true))
    }
}
#endif

extension Store {
    func manageModel(_ enable:Bool){
        guard url != nil, OnDevice.available else{return}
        if enable {Task { await OnDevice.main.warm() }}
        else {
            generation?.cancel();generation=nil;waitingFor=nil;fragment=""
            Task {await OnDevice.main.close()}
        }
    }
}
#if os(macOS)
@MainActor final class Shutdown:NSObject,NSApplicationDelegate {
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        Task {await OnDevice.main.close();sender.reply(toApplicationShouldTerminate:true)}
        return .terminateLater
    }
}
#endif
