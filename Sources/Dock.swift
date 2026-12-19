import SwiftUI
#if os(iOS)
import UIKit
#endif

enum DockAction:String,CaseIterable,Identifiable{
    case task,journal,day,body,bill,visit,post,account,mode,calendar,queries,table,tracks,changes,prefs,search,mail,quick,wish,reset,health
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
        case .queries:("bookmark","取数","Queries")
        case .table:("tablecells","表格","Table")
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
    static let initial:[[DockAction]]=[[.task,.journal,.day],[.body,.bill,.visit],[.post,.account,.mode],[.calendar,.table,.queries],[.tracks,.changes,.prefs]]
}
extension Store{
    var tabNames:[String] {en ? ["Master","Portal","Feed","Atlas","Me"]:["Master","门户","动态","Atlas","我"]}
    func dockChoices(_ i:Int)->[DockAction]{
        let list=(studio.fan[String(i)] ?? []).compactMap{DockAction(rawValue:$0)}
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
            if i==3 {table=nil;focusDate=dayStart(now);atlasMode=0}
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
        case .calendar,.table,.queries:openAtlas();atlasMode=action == .calendar ? 0:action == .table ? 1:2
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
struct Dock:View{
    @EnvironmentObject var s:Store
    let icons=["bubble.left","square.grid.2x2","safari","tablecells","person"]
    @State private var pressing:Int?
    @State private var opened:Int?
    @State private var hot:Int?
    @State private var dragTarget:Int?
    @State private var timer:Task<Void,Never>?
    @State private var moved=false
    @Environment(\.accessibilityReduceMotion) var reduce
    func haptic(){
        #if os(iOS)
        if !s.book.quiet{UISelectionFeedbackGenerator().selectionChanged()}
        #endif
    }
    func cancel(){timer?.cancel();pressing=nil;opened=nil;hot=nil;moved=false}
    func points(_ i:Int,_ width:CGFloat)->[CGPoint]{
        let x=(CGFloat(i)+0.5)*width/5
        let mid=max(112,min(width-112,x))
        return [CGPoint(x:mid-74,y:-63),CGPoint(x:mid,y:-103),CGPoint(x:mid+74,y:-63),CGPoint(x:mid,y:-191)]
    }
    func gesture(_ i:Int,_ width:CGFloat)->some Gesture{
        DragGesture(minimumDistance:0,coordinateSpace:.named("lifeDock")).onChanged{v in
            if pressing==nil{
                pressing=i;moved=false;hot=nil
                timer=Task{@MainActor in
                    try? await Task.sleep(nanoseconds:315_000_000)
                    if !Task.isCancelled && pressing==i{
                        withAnimation(reduce || s.book.quiet ? nil:.easeOut(duration:0.12)){opened=i};haptic()
                    }
                }
            }
            if abs(v.translation.height)+abs(v.translation.width)>12 {moved=true}
            if opened==i{
                let loc=v.location
                let found=points(i,width).firstIndex{hypot($0.x-loc.x,$0.y-loc.y)<37}
                if found != hot {hot=found;if found != nil{haptic()}}
            }
        }.onEnded{v in
            let target=hot,wasOpen=opened==i
            if wasOpen && !moved {pressing=nil;return}
            let tapped = !moved
            cancel()
            if wasOpen,let target{s.runSlot(i,target)}
            else if tapped{s.selectTab(i)}
        }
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
                    Glyph(w==nil ? action.info.0:"square.grid.2x2",17).foregroundStyle(hot==j ? Color.white:Color.ink).frame(width:44,height:44)
                        .background(hot==j ? Color.ink:Color.white,in:Circle()).overlay(Circle().stroke(Color.rule,lineWidth:0.8))
                    Text(w?.name ?? action.name(s.en)).font(.system(size:11.5)).lineLimit(1)
                }.frame(width:71,height:72)
            }.scaleEffect(hot==j ? 1.08:1).position(coords[j])
        }
        Button{cancel()}label:{Glyph("xmark",15).foregroundStyle(.white).frame(width:41,height:41).background(Color.ink,in:Circle())}
        .position(x:(CGFloat(i)+0.5)*width/5,y:25)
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
                        .accessibilityAction(named:Text(s.tr("快捷方式","Shortcuts"))){opened=i}
                        .dropDestination(for:String.self){items,_ in
                            guard let text=items.first,text.hasPrefix(s.dragKey),let id=UUID(uuidString:String(text.dropFirst(s.dragKey.count))),s.item(id) != nil else{return false}
                            s.take(id,to:i);return true
                        }isTargeted:{over in if over{dragTarget=i}else if dragTarget==i{dragTarget=nil}}
                    }
                }
                if let i=opened{ZStack{wheel(i,g.size.width)}.allowsHitTesting(pressing==nil)}
            }.frame(width:g.size.width,height:49,alignment:.topLeading).coordinateSpace(name:"lifeDock")
        }.frame(height:49).onDisappear{cancel()}
    }
}

