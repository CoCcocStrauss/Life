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
    var inverse=false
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
            c.fill(p,with:.color(inverse ? .white:.ink))
            for x in [7,15] { c.fill(Path(roundedRect:CGRect(x:x,y:10,width:2,height:4), cornerRadius:1), with:.color(inverse ? .ink:.white)) }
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
        let colors=ChatPalette(tint:s.tab == 0 ? s.book.design.tint : 0xffffff)
        return ZStack(alignment:.bottom) {
            VStack(spacing:0) {
                ZStack {
                VStack(spacing:0){
                if s.tab != 4 {ZStack {
                    HStack {
                        if s.tab == 0 {
                            IconKey("clock.arrow.circlepath",s.tr("对话记录","History")) { s.table = Extraction(.chat); s.tab = 3 }
                        }else if s.tab==1 {
                            IconKey("magnifyingglass",s.tr("查找","Find"),17){s.push(.screen(.search))}
                        } else if s.tab == 3 && s.table != nil {
                            IconKey("chevron.left",labels[3],16){s.table=nil}
                        }
                        Spacer()
                        if s.tab==1 {
                            IconKey("slider.horizontal.3",s.tr("排列","Arrange"),16){s.panel = .layout(nil)}
                            IconKey("clock.arrow.circlepath",s.tr("最近变化","Changes"),17){s.panel = .screen(.changes)}
                                .overlay(alignment:.topTrailing){if s.hasHint{Capsule().frame(width:8,height:3).offset(x:-2,y:5)}}
                        }
                        if s.tab == 2 {
                            IconKey(s.feedSearching ? "xmark" : "magnifyingglass",s.tr("搜索","Search"),17) {
                                s.feedSearching.toggle()
                                if !s.feedSearching { s.feedQuery="" }
                            }
                            IconKey("square.and.pencil",s.tr("发动态","Post"),17){s.panel = .write(.memory,nil)}
                        }
                        if s.tab == 0 {IconKey("calendar",s.tr("每日总览","Daily plan"),17){s.showDay()}}
                    }
                    if s.tab == 0 {
                        Button { s.panel = .cover } label: {
                            HStack(spacing:6) {
                                Pet(inverse:colors.dark)
                                Text("Master").font(.system(size:16,weight:.semibold))
                                if !s.personal { Text(s.tr("示例","Demo")).font(.system(size:11)).foregroundStyle(colors.secondary) }
                            }
                                .frame(height:42)
                        }.accessibilityLabel(s.tr("Master 封面","Master cover"))
                    } else { Text(s.tab == 3 ? (s.table?.label(s.en) ?? labels[3]) : labels[s.tab]).lineLimit(1).frame(maxWidth:230).font(.system(size:16,weight:.semibold)) }
                }.padding(.horizontal,7).frame(height:46).foregroundStyle(colors.text)}
                Group {
                    switch s.tab {
                    case 0: ChatPage()
                    case 1: PortalPage().id(s.topSignal)
                    case 2: FeedPage()
                    case 3: if s.table != nil {ArchivePage()}else{AtlasHome()}
                    default: MePage()
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                }
                .environment(\.chatColors,colors)
                .background {
                    if s.tab == 0 {
                        colors.page.ignoresSafeArea(.container,edges:[.top,.horizontal])
                    }
                }
                .allowsHitTesting(s.panel==nil).accessibilityHidden(s.panel != nil)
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
        .tint(.ink)
        #if os(iOS)
        .environment(\.colorScheme,.light)
        .preferredColorScheme(colors.dark && s.panel == nil ? .dark:.light)
        #else
        .preferredColorScheme(.light)
        #endif
        .animation(reduce || s.book.quiet ? nil:.easeOut(duration:0.18),value:s.panel)
        .onChange(of:s.panel){old,new in
            if new==nil{
                s.quickSource=nil;s.chatFormOrigin=nil;s.seedPrice="";s.seedTime=""
            }else if old==nil{s.toastText="";s.undoSaved=nil}
            s.refreshUpdates()
        }
    }
    var body:some View {
        layout
        .onAppear{s.refreshUpdates();s.incoming();s.checkIn();s.knowledgeActive=true;s.scheduleKnowledge()}
        .onChange(of:s.tab){_,v in if v==2 {s.refreshEdition()};if v==0 {s.checkIn()}}
        .onReceive(NotificationCenter.default.publisher(for:Notification.Name("LifeIncoming"))){_ in s.incoming()}
        .onChange(of:s.dailyCopy){_,_ in s.refreshDigest()}
        .onChange(of:phase){ _,phase in if phase == .active {s.tick();s.renewRules();s.incoming();s.checkIn();s.knowledgeActive=true;s.scheduleKnowledge()} else if phase == .background {s.knowledgeActive=false;s.stopKnowledge();s.manageModel(false)} }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.didReceiveMemoryWarningNotification)){_ in s.manageModel(false,memoryWarning:true)}
        #endif
        .onReceive(Timer.publish(every:1,on:.main,in:.common).autoconnect()){_ in let prior=s.now;s.tick();if prior != s.now && phase == .active {s.refreshUpdates();s.checkIn();s.scheduleKnowledge()}}
        .alert("Life",isPresented:Binding(get:{s.error != nil},set:{if !$0{s.error=nil}})) {
            Button("OK"){s.error=nil}
        } message:{Text(s.error ?? "")}
    }
}

struct CoverSticker:Identifiable,Codable,Equatable {
    var id=UUID()
    var symbol:String
    var x:Double
    var y:Double
    var size:Double=30
    var angle:Double=0
    func point(in area:CGSize)->CGPoint {
        let r=min(CGFloat(size)*0.59,min(area.width,area.height)/2)
        return CGPoint(x:min(max(r,area.width*x),area.width-r),y:min(max(r,area.height*y),area.height-r))
    }
    mutating func move(to location:CGPoint,in area:CGSize) {
        guard area.width>0,area.height>0 else{return}
        x=location.x/area.width;y=location.y/area.height
        let p=point(in:area)
        x=p.x/area.width;y=p.y/area.height
    }
}
struct CoverStyle:Codable,Equatable {
    var tint:Int=0xffffff
    var stickers:[CoverSticker]=[]
    static let options=[0xffffff,0xecebec,0xd9e5fa,0xdceee4,0xffefcb,0xf9dcd9,0xeae0fb,0x24252a]
    static func color(_ n:Int)->Color {
        Color(.sRGB,red:Double((n>>16)&255)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
    }
    static func code(_ color:Color)->Int {
        let value=color.resolve(in:EnvironmentValues())
        func channel(_ v:Float)->Int{min(255,max(0,Int((v*255).rounded())))}
        return channel(value.red)*65536+channel(value.green)*256+channel(value.blue)
    }
    static func emoji(_ text:String)->[String]{
        text.compactMap{c in
            let symbols=c.unicodeScalars
            guard symbols.contains(where:{$0.properties.isEmojiPresentation || $0.value==0xfe0f || ($0.properties.isEmoji && $0.value>255)}) else{return nil}
            return String(c)
        }
    }
    @discardableResult mutating func append(_ emoji:String)->UUID {
        let points:[(Double,Double)]=[(0.12,0.43),(0.88,0.62),(0.69,0.20),(0.32,0.80),(0.44,0.20),(0.58,0.80)]
        let point=points[stickers.count % points.count]
        let value=CoverSticker(symbol:emoji,x:point.0,y:point.1,angle:stickers.count % 2 == 0 ? -10:10)
        stickers.append(value)
        return value.id
    }
}
extension Book {
    var design:CoverStyle{
        canvas ?? CoverStyle(tint:cover==1 ? 0xecebec:cover==2 ? 0xd9e5fa:0xffffff)
    }
}
struct ChatPalette:Equatable {
    let tint:Int
    let luminance:Double
    init(tint:Int=0xffffff) {
        self.tint=tint
        func linear(_ channel:Int)->Double {
            let v=Double(channel & 255)/255
            return v<=0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
        }
        luminance=0.2126*linear(tint>>16)+0.7152*linear(tint>>8)+0.0722*linear(tint)
    }
    var dark:Bool {luminance<0.18}
    var plain:Bool {tint==0xffffff}
    var page:Color {CoverStyle.color(tint)}
    var text:Color {dark ? .white:(luminance<0.28 ? .black:.ink)}
    var secondary:Color {
        if luminance>0.72 {return .sub}
        if luminance<0.065 {return Color(white:0.82)}
        return text
    }
    var incoming:Color {
        if dark {return Color(white:luminance<0.065 ? 0.25:0.09)}
        return luminance>0.90 ? .fog:.white
    }
    var outgoing:Color {dark ? Color(white:0.95):.ink}
    var onIncoming:Color {dark ? .white:.ink}
    var onOutgoing:Color {dark ? .ink:.white}
    var control:Color {plain ? .fog:.white}
}
private struct ChatColorsKey:EnvironmentKey {
    static let defaultValue=ChatPalette()
}
extension EnvironmentValues {
    var chatColors:ChatPalette {
        get {self[ChatColorsKey.self]}
        set {self[ChatColorsKey.self]=newValue}
    }
}
struct CoverBackground:View{
    let tint:Int
    var photo:Data?
    var body:some View{
        GeometryReader{geo in
            CoverStyle.color(tint)
            if let photo {
                #if os(macOS)
                if let image=NSImage(data:photo){
                    Image(nsImage:image).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height)
                }
                #else
                if let image=UIImage(data:photo){
                    Image(uiImage:image).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height)
                }
                #endif
            }
        }.clipped()
    }
}
struct StickerMark:View{
    let mark:CoverSticker
    var selected=false
    var body:some View{
        Text(mark.symbol).font(.system(size:mark.size)).fixedSize()
            .rotationEffect(.degrees(mark.angle))
            .frame(width:mark.size+10,height:mark.size+10)
            .background{if selected {Circle().stroke(Color.ink,lineWidth:1).background(Circle().stroke(.white,lineWidth:3))}}
    }
}
struct CoverArt:View{
    var style:CoverStyle
    var photo:Data?
    var body:some View{
        GeometryReader{proxy in
            CoverBackground(tint:style.tint,photo:photo)
            ForEach(style.stickers){mark in
                StickerMark(mark:mark).position(mark.point(in:proxy.size))
            }
        }.clipped()
    }
}
enum SpaceSelection {
    static let key = "Life.usePersonalSpace"
}

struct LifeRoot: View {
    @AppStorage(SpaceSelection.key) private var personal = true
    @State private var retry = UUID()
    @State private var notice:String?

    var body: some View {
        ActiveSpace(personal: personal, retry: { retry = UUID() }, switchSpace: { personal.toggle() }, erased:{notice=$0;retry=UUID()})
            .id(personal).id(retry)
            .alert("Life",isPresented:Binding(get:{notice != nil},set:{if !$0{notice=nil}})){Button("OK"){notice=nil}}message:{Text(notice ?? "")}
    }
}

private struct ActiveSpace: View {
    @StateObject private var store: Store
    let retry: () -> Void
    let switchSpace: () -> Void

    let erased:(String)->Void
    init(personal: Bool, retry: @escaping () -> Void, switchSpace: @escaping () -> Void,erased:@escaping (String)->Void) {
        self.erased=erased
        _store = StateObject(wrappedValue: Store(personal: personal))
        self.retry = retry
        self.switchSpace = switchSpace
    }

    var body: some View {
        if store.storageFailed {
            VStack(spacing: 18) {
                Glyph("externaldrive.badge.exclamationmark", 24)
                Text(store.url == nil ? store.tr("无法打开记录", "Couldn’t open records")
                     : store.tr("更改没有保存", "Changes weren’t saved")).fontWeight(.medium)
                Text(store.error ?? "").font(.system(size: 12)).foregroundStyle(Color.sub)
                    .multilineTextAlignment(.center)
                Button(store.tr("重新读取", "Reload")) { store.leaveSpace(); retry() }
                Button(store.personal ? store.tr("打开示例", "Open demo") : store.tr("打开个人空间", "Open personal space")) {
                    store.leaveSpace()
                    switchSpace()
                }
            }.padding(30).font(.system(size: 14)).tint(.primary)
        } else {
            Dashboard().environmentObject(store)
                .onChange(of:store.eraseReport){_,r in if let r {erased(r)}}
        }
    }
}

#if !CAPTURE && !VERIFY
@main struct LifeDemo: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(Shutdown.self) var delegate
    #endif
    var body: some Scene {
        #if os(macOS)
        Window("Life 0.5.8",id:"preview") {
            LifeRoot()
                .frame(minWidth:340,idealWidth:393,maxWidth:500,minHeight:550,idealHeight:790)
        }.defaultSize(width:393,height:790).windowResizability(.contentSize)
        #else
        WindowGroup {LifeRoot()}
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
    func manageModel(_ enable:Bool,memoryWarning:Bool=false) {
        // Start inference only when there is a real request, never on launch or tab changes.
        guard !enable else{return}
        readingIntent?.cancel();readingIntent=nil
        if memoryWarning {modelRestUntil=Date().addingTimeInterval(90)}
        if let key=waitingModelID {interruptGeneration(key)}
        stopAtlasThinking()
        cloudContext=MasterContext()
    }
}
#if os(macOS)
@MainActor final class Shutdown:NSObject,NSApplicationDelegate {
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        return .terminateNow
    }
}
#endif
