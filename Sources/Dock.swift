import SwiftUI
#if os(iOS)
import UIKit
#endif

enum DockAction:String,CaseIterable,Identifiable{
    case task,journal,day,body,bill,visit,post,account,mode,calendar,filterAtlas,queries,tracks,changes,prefs,search,mail,quick,wish,reset,health
    var id:String{rawValue}
    var info:(String,String,String){
        switch self{
        case .task:("checkmark.circle","待办","Task")
        case .journal:("square.and.pencil","日记","Journal")
        case .day:("calendar","今天","Today")
        case .body:("heart.text.square","身体感受","Body")
        case .bill:("creditcard","收支","Payments")
        case .visit:("person.2","约见","Meetups")
        case .post:("square.and.pencil","发动态","Post")
        case .account:("person.crop.circle","账号","Accounts")
        case .mode:("arrow.left.arrow.right","换一栏","Switch")
        case .calendar:("calendar","日历","Calendar")
        case .filterAtlas:("line.3.horizontal.decrease","筛选","Filter")
        case .queries:("bookmark","取数","Queries")
        case .tracks:("flag","主线","Tracks")
        case .changes:("clock.arrow.circlepath","变化","Changes")
        case .prefs:("slider.horizontal.3","偏好","Settings")
        case .search:("magnifyingglass","查找","Find")
        case .mail:("envelope","投递","Mail")
        case .quick:("clock","十分钟","10 min")
        case .wish:("heart","心愿","Wish")
        case .reset:("arrow.uturn.backward","重新开始","Reset")
        case .health:("target","健康管理","Plans")
        }
    }
    func name(_ en:Bool)->String{en ? info.2:info.1}
    static let initial:[[DockAction]]=[[.task,.journal,.day],[.body,.bill,.visit],[.post,.account,.mode],[.calendar,.filterAtlas,.queries],[.tracks,.changes,.prefs]]
}
extension Store{
    var tabNames:[String] {en ? ["Master","Portal","Feed","Atlas","Me"]:["Master","门户","动态","Atlas","我"]}
    func dockChoices(_ i:Int)->[DockAction]{
        let list=(studio.fan[String(i)] ?? []).compactMap{DockAction(rawValue:$0=="table" ? "filterAtlas":$0)}
        return list.count==3 ? list:DockAction.initial[i]
    }
    func slotTool(_ tab:Int,_ index:Int)->ProjectTool?{
        guard let id=studio.toolSlots?["\(tab)/\(index)"] else{return nil}
        return activeTools.first{$0.id==id}
    }
    func setToolSlot(_ tab:Int,_ index:Int,_ id:UUID?){
        var slots=studio.toolSlots ?? [:]
        let key="\(tab)/\(index)"
        if let id,let old=slots.first(where:{$0.value==id && $0.key.hasPrefix("\(tab)/")})?.key{
            slots[old]=slots[key]
        }
        slots[key]=id
        studio.toolSlots=slots
    }
    func showDataCatalog(){
        if panel == .screen(.dataCatalog) {return}
        if case .screen(.catalogTable)=panel,history.last == .screen(.dataCatalog) {back();return}
        panel=nil
        tab=3
        catalogSearch="";catalogFolded=[]
        panel = .screen(.dataCatalog)
    }
    // Returning after a drag cancels. A stationary release is the Atlas shortcut.
    func finishDockHold(tab i:Int,result:DockMenu.Result?) {
        switch result {
        case .catalog:showDataCatalog()
        case .slot(let slot):runSlot(i,slot)
        case nil:break
        }
    }
    func runSlot(_ i:Int,_ j:Int){
        if let w=slotTool(i,j){panel=nil;panel = .screen(.custom(w.id));return}
        runDock((dockChoices(i)+[.search])[j])
    }
    func setSlot(_ tab:Int,_ index:Int,_ value:DockAction){
        setToolSlot(tab,index,nil)
        var names=dockChoices(tab)
        if let pos=names.firstIndex(of:value){names.swapAt(pos,index)}else{names[index]=value}
        studio.fan[String(tab)]=names.map(\.rawValue)
    }
    func selectTab(_ i:Int){
        if panel != nil{panel=nil}
        else if i==tab{
            topSignal+=1
            if i==3 {openAtlas()}
        }
        tab=i
    }
    func runDock(_ action:DockAction){
        panel=nil
        switch action{
        case .task:panel = .plan(nil,nil,nil,nil)
        case .journal:panel = .write(.journal,nil)
        case .day:showDay()
        case .body:panel = .entry("symptom",nil,nil)
        case .bill:panel = .entry("expense",nil,nil)
        case .visit:panel = .appointment(nil,"",.idea)
        case .post:panel = .write(.memory,nil)
        case .account:panel = .mix
        case .mode:tab=2;feedMode=(feedMode+1)%4
        case .calendar,.queries,.filterAtlas:
            table=nil;tab=3
            if action == .filterAtlas {atlasFilterOpen=true}
            else {atlasMode=action == .calendar ? 0:1}
        case .tracks:panel = .tracks
        case .changes:panel = .screen(.changes)
        case .prefs:panel = .settings
        case .search:panel = .screen(.search)
        case .mail:panel = .mail(.note)
        case .quick:panel = .quick
        case .reset:panel = .reset
        case .wish:panel = .entry("try",nil,nil)
        case .health:panel = .screen(.health)
        }
    }
}
// The menu has no persisted state. Only a recognized long press can start tracking.
struct DockMenu: Equatable {
    private enum Mode:Equatable {case closed,tracking(Int),pinned(Int)}
    private var mode=Mode.closed
    private(set) var moved=false
    private(set) var hot:Int?
    var opened:Int? {
        switch mode {case .closed:return nil;case .tracking(let i),.pinned(let i):return i}
    }
    var tracking:Bool {if case .tracking=mode{return true};return false}
    mutating func close(){self=DockMenu()}
    mutating func pin(_ tab:Int){
        close()
        mode = .pinned(tab)
    }
    mutating func track(_ tab:Int,dragged:Bool,target:Int?){
        if mode == .closed {mode = .tracking(tab)}
        guard mode == .tracking(tab) else{return}
        moved = moved || dragged
        hot=target
    }
    mutating func cancelTouch(){if tracking {close()}}
    enum Result:Equatable {case catalog,slot(Int)}
    static func destination(_ tab:Int,dragged:Bool,target:Int?)->Result? {
        if dragged {return target.map(Result.slot)}
        return tab==3 ? .catalog:nil
    }
    mutating func release(_ tab:Int,dragged:Bool,target:Int?)->Result? {
        guard mode == .tracking(tab) else{return nil}
        let didMove=moved || dragged
        close()
        if !didMove && tab != 3 {pin(tab)}
        return Self.destination(tab,dragged:didMove,target:target)
    }
}

struct Dock:View{
    @EnvironmentObject var s:Store
    let icons=["bubble.left","square.grid.2x2","safari","tray.full","person"]
    @State private var menu=DockMenu()
    @State private var dragTarget:Int?
    @GestureState private var holding=false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) var reduce
    func haptic(){
        #if os(iOS)
        if !s.book.quiet{UISelectionFeedbackGenerator().selectionChanged()}
        #endif
    }
    func cancel(){menu.close()}
    func points(_ i:Int,_ width:CGFloat)->[CGPoint]{
        let x=(CGFloat(i)+0.5)*width/5
        let mid=max(112,min(width-112,x))
        return [CGPoint(x:mid-74,y:-63),CGPoint(x:mid,y:-103),CGPoint(x:mid+74,y:-63),CGPoint(x:mid,y:-191)]
    }
    private func motion(_ v:DragGesture.Value?,_ i:Int,_ width:CGFloat)->(moved:Bool,target:Int?){
        guard let v else{return (false,nil)}
        let moved=abs(v.translation.height)+abs(v.translation.width)>12
        let found=points(i,width).firstIndex{hypot($0.x-v.location.x,$0.y-v.location.y)<37}
        return (moved,found)
    }
    func gesture(_ i:Int,_ width:CGFloat)->some Gesture{
        let hold=LongPressGesture(minimumDuration:0.35,maximumDistance:12)
            .sequenced(before:DragGesture(minimumDistance:0,coordinateSpace:.named("lifeDock")))
            .updating($holding){value,active,_ in
                if case .second(true,_)=value {active=true}
            }
            .onChanged{value in
                guard phase == .active,case .second(true,let drag)=value else{return}
                let hit=motion(drag,i,width)
                let first=menu.opened==nil
                let previous=menu.hot
                withAnimation(!first || reduce || s.book.quiet ? nil:.easeOut(duration:0.12)){
                    menu.track(i,dragged:hit.moved,target:hit.target)
                }
                if first || (hit.target != nil && previous != hit.target) {haptic()}
            }
        func finish(_ drag:DragGesture.Value?) {
            guard phase == .active else{cancel();return}
            let hit=motion(drag,i,width)
            s.finishDockHold(tab:i,result:menu.release(i,dragged:hit.moved,target:hit.target))
        }
        func select() {
            guard phase == .active else{return}
            cancel()
            s.selectTab(i)
        }
        #if os(macOS)
        // On macOS an exclusive long-press sequence can consume a short mouse click.
        // Decide once on release so a successful hold never switches tabs as well.
        return hold.simultaneously(with:TapGesture()).onEnded { value in
            if case .second(true,let drag)? = value.first {finish(drag)}
            else if value.second != nil {select()}
            else {cancel()}
        }
        #else
        return hold.onEnded {value in
            guard case .second(true,let drag)=value else{cancel();return}
            finish(drag)
        }.exclusively(before:TapGesture().onEnded{select()})
        #endif
    }
    @ViewBuilder func wheel(_ i:Int,_ width:CGFloat)->some View{
        let options=s.dockChoices(i)+[.search]
        let coords=points(i,width)
        Color.white.opacity(0.92).frame(width:width,height:1600).position(x:width/2,y:50-800).onTapGesture{cancel()}
        ForEach(options.indices,id:\.self){j in
            let action=options[j]
            let w=s.slotTool(i,j)
            Button{cancel();s.runSlot(i,j)}label:{
                VStack(spacing:6){
                    Glyph(w==nil ? action.info.0:"square.grid.2x2",17).foregroundStyle(menu.hot==j ? Color.white:Color.ink).frame(width:44,height:44)
                        .background(menu.hot==j ? Color.ink:Color.white,in:Circle()).overlay(Circle().stroke(Color.rule,lineWidth:0.8))
                    Text(w?.name ?? action.name(s.en)).font(.system(size:11.5)).lineLimit(1)
                }.frame(width:71,height:72)
            }.scaleEffect(menu.hot==j ? 1.08:1).position(coords[j])
        }
        let origin=(CGFloat(i)+0.5)*width/5
        if i==3 && !menu.moved {
            Text(s.tr("全部数据","All data")).font(.system(size:12.5,weight:.medium))
                .position(x:origin,y:-16).allowsHitTesting(false)
            Button{cancel();s.showDataCatalog()}label:{
                Glyph("tray.full.fill",17).foregroundStyle(.white).frame(width:41,height:41).background(Color.ink,in:Circle())
            }.position(x:origin,y:25).accessibilityLabel(s.tr("全部数据","All data"))
        } else {
            Button{cancel()}label:{Glyph("xmark",15).foregroundStyle(.white).frame(width:41,height:41).background(Color.ink,in:Circle())}
                .position(x:origin,y:25).accessibilityLabel(s.tr("取消","Cancel"))
        }
    }
    var body:some View{
        GeometryReader{g in
            ZStack(alignment:.topLeading){
                HStack(spacing:0){
                    ForEach(0..<5,id:\.self){i in
                        VStack(spacing:3){
                            Glyph(icons[i]+(s.tab==i ? ".fill":""),19)
                                .overlay(alignment:.topTrailing){
                                    if i==1 && s.hasHint && (s.tab != 1 || s.panel != nil){Capsule().frame(width:7,height:3).offset(x:6,y:-3)}
                                }
                            if dragTarget != nil{Text(carryName(i,s.en)).font(.system(size:10))}
                        }.foregroundStyle(dragTarget==i ? Color.white:s.tab==i ? Color.ink:Color.sub)
                        .frame(maxWidth:.infinity).frame(height:49).background(dragTarget==i ? Color.ink:Color.white)
                        .contentShape(Rectangle()).gesture(gesture(i,g.size.width))
                        .accessibilityElement(children:.ignore).accessibilityLabel(s.tabNames[i]).accessibilityAddTraits(.isButton)
                        .accessibilityAction{s.selectTab(i)}
                        .accessibilityActions {
                            if i==3 { Button(s.tr("全部数据","All data")){cancel();s.showDataCatalog()} }
                        }
                        .accessibilityAction(named:Text(s.tr("快捷方式","Shortcuts"))){
                            if phase == .active {menu.pin(i)}
                        }
                        .dropDestination(for:String.self){items,_ in
                            guard let text=items.first,text.hasPrefix(s.dragKey),let id=UUID(uuidString:String(text.dropFirst(s.dragKey.count))),s.item(id) != nil else{return false}
                            s.take(id,to:i);return true
                        }isTargeted:{over in if over{dragTarget=i}else if dragTarget==i{dragTarget=nil}}
                    }
                }
                if phase == .active,let i=menu.opened {
                    ZStack{wheel(i,g.size.width)}.allowsHitTesting(!menu.tracking)
                }
            }.frame(width:g.size.width,height:49,alignment:.topLeading).coordinateSpace(name:"lifeDock")
        }.frame(height:49)
        .onChange(of:holding){_,active in if !active {menu.cancelTouch()}}
        .onChange(of:phase,initial:true){_,_ in cancel();dragTarget=nil}
        .onChange(of:s.tab){_,_ in cancel()}
        .onChange(of:s.panel){_,_ in cancel()}
        .onDisappear{cancel()}
    }
}

