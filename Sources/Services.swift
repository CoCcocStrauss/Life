import SwiftUI

extension Kind {
    func serviceTitle(_ en:Bool)->String{
        switch self {
        case .people:return en ? "Friends":"好友簿"
        case .things:return en ? "Belongings":"物品柜"
        case .wish:return en ? "Wishlist":"心愿单"
        case .clips:return en ? "Saved":"收藏夹"
        case .places:return en ? "Places":"地点簿"
        case .finance:return en ? "Ledger":"账本"
        case .care:return en ? "Health":"健康"
        case .pages:return en ? "Notebook":"手记"
        default:return title(en)
        }
    }
}
enum ServiceGroup:Int,CaseIterable,Identifiable {
    case health=3,money=4,people=0,keep=2,words=5,items=1,projects=6
    var id:Int{rawValue}
    var room:Kind?{
        switch self {
        case .people:return .people
        case .items:return .things
        case .health:return .care
        case .money:return .finance
        case .words:return .pages
        default:return nil
        }
    }
    func title(_ en:Bool)->String{
        if let room {return room.serviceTitle(en)}
        return self == .keep ? (en ? "Library":"收藏与心愿"):(en ? "Current projects":"阶段工具")
    }
    var available:[String]{
        switch self {
        case .people:return ["visit","birthday","gift","map"]
        case .items:return ["closet","location","borrow","stock"]
        case .health:return ["measure","symptom","doctor","mood"]
        case .money:return ["expense","budget","subscription","balances"]
        case .words:return ["journal","decision","lesson","letter"]
        default:return []
        }
    }
}
extension Store{
    var serviceGroups:[ServiceGroup]{
        let saved=(book.groupOrder ?? []).compactMap(ServiceGroup.init(rawValue:))
        return (saved+ServiceGroup.allCases.filter{!saved.contains($0)})
    }
    func serviceDoors(_ group:ServiceGroup)->[Desk]{
        let allowed=group.available
        let chosen=group.room.flatMap{book.shortcuts?[$0.rawValue]}
        return (chosen ?? Array(allowed.prefix(4))).filter{allowed.contains($0)}.compactMap{Desk.byID[$0]}
    }
}
struct ToolFace:View{
    let symbol:String
    let title:String
    init(_ symbol:String,_ title:String){self.symbol=symbol;self.title=title}
    var body:some View{
        VStack(spacing:7){
            Glyph(symbol,18).frame(height:22)
            Text(title).font(.system(size:11.5)).lineLimit(1).minimumScaleFactor(0.79)
        }.frame(maxWidth:.infinity,minHeight:49).contentShape(Rectangle())
    }
}
struct PortalPage:View {
    @EnvironmentObject var s:Store
    @State var folded=Set<ServiceGroup>()
    var body:some View{
        ScrollView{
            LazyVStack(alignment:.leading,spacing:0){
                ForEach(s.book.views.filter{s.studio.pinned.contains($0.id)}){v in
                    Line5(icon:"bookmark",text:v.label(s.en)){s.openAtlas(v)}
                }
                ForEach(s.serviceGroups){group in
                    section(group)
                    Divider()
                }
            }.padding(.horizontal,18).padding(.bottom,16)
        }
    }
    @ViewBuilder func section(_ group:ServiceGroup)->some View{
        let doors=s.serviceDoors(group)
        HStack(spacing:8){
            if let room=group.room{
                Button{s.panel = .section(room)}label:{
                    HStack(spacing:7){Text(group.title(s.en)).font(.system(size:14.5,weight:.semibold));Glyph("chevron.right",10,.medium);Spacer()}.frame(height:42)
                }.contextMenu{Button(s.tr("编辑快捷方式","Edit shortcuts")){s.panel = .layout(room)}}
            }else{
                Button{s.push(.screen(group == .keep ? .library:.studio))}label:{HStack{Text(group.title(s.en)).font(.system(size:14.5,weight:.semibold));Glyph("chevron.right",10);Spacer()}}
            }
            if group == .health{
                Button{s.push(.screen(.health))}label:{HStack(spacing:5){Text(s.tr("健康管理","Plans"));Glyph("chevron.right",10)}.font(.system(size:12)).frame(height:42)}
            }else{
                IconKey(folded.contains(group) ? "plus":"minus",s.tr("收起或展开","Collapse or expand"),12){
                    withAnimation(.easeOut(duration:0.16)){if !folded.insert(group).inserted{folded.remove(group)}}
                }.padding(.trailing,-10)
            }
        }
        if !folded.contains(group) {
            if group == .keep {
                LibraryDoors().padding(.bottom,10)
            }else if group == .projects{
                ProjectDoors().padding(.bottom,10)
            }else if !doors.isEmpty {DoorGrid(items:doors).padding(.bottom,11)}
        }
    }
}
// Inline modes, with search only when requested.
struct ToolModes:View {
    let titles:[String]
    @Binding var choice:Int
    var body:some View{
        ScrollViewReader{reader in
            ScrollView(.horizontal,showsIndicators:false){
                HStack(spacing:22){
                    ForEach(titles.indices,id:\.self){i in
                        Button{choice=i}label:{
                            Text(titles[i]).font(.system(size:14,weight:choice==i ? .semibold:.regular))
                                .foregroundStyle(choice==i ? Color.ink:Color.sub).fixedSize().frame(minHeight:43)
                        }.accessibilityAddTraits(choice==i ? .isSelected:[]).id(i)
                    }
                }
            }.fixedSize(horizontal:false,vertical:true)
            .onChange(of:choice){_,i in reader.scrollTo(i)}
        }
    }
}
struct ToolStrip<Actions:View>:View{
    @EnvironmentObject var s:Store
    var titles:[String]
    @Binding var choice:Int
    @Binding var find:String
    @ViewBuilder let actions:()->Actions
    @State var expanded=false
    @FocusState private var typing:Bool
    var body:some View{
        HStack(spacing:0){
            if expanded || !find.isEmpty || titles.isEmpty {
                HStack(spacing:10){
                    Glyph("magnifyingglass",15)
                    TextField(s.tr("搜索","Search"),text:$find).textFieldStyle(.plain).focused($typing)
                    if !find.isEmpty || expanded{
                        IconKey("xmark",s.tr("收起","Close"),13){find="";expanded=false;typing=false}
                    }
                }.frame(minHeight:44)
            }else{
                ToolModes(titles:titles,choice:$choice)
                IconKey("magnifyingglass",s.tr("搜索","Search"),16){expanded=true;typing=true}
            }
            actions()
        }.padding(.trailing,-9).frame(minHeight:48).padding(.bottom,6)
    }
}
struct Arrange:View {
    @EnvironmentObject var s:Store
    let room:Kind?
    func move(_ i:Int,_ step:Int){
        var rows=s.serviceGroups
        if rows.indices.contains(i+step){rows.swapAt(i,i+step);s.book.groupOrder=rows.map(\.rawValue)}
    }
    var body:some View{
        ScrollView{
            if let room,let group=ServiceGroup.allCases.first(where:{$0.room==room}){
                let selected=s.serviceDoors(group).map(\.id)
                ForEach(group.available.compactMap{Desk.byID[$0]}){t in
                    Button{
                        var all=s.book.shortcuts ?? [:]
                        all[room.rawValue]=selected.contains(t.id) ? selected.filter{$0 != t.id}:selected+[t.id]
                        s.book.shortcuts=all
                    }label:{
                        HStack{Glyph(t.symbol,16).frame(width:23);Text(t.title(s.en));Spacer()
                            if let n=selected.firstIndex(of:t.id){Text(String(n+1)).font(.system(size:12)).frame(width:23,height:23).background(Color.fog,in:Circle())}
                            else {Glyph("circle",18).foregroundStyle(Color.sub)}
                        }.frame(height:41)
                    }
                }
                Button(s.tr("恢复默认","Reset shortcuts")){s.book.shortcuts?[room.rawValue]=nil}.padding(.vertical)
            } else{
                ForEach(s.book.views){v in
                    Button{
                        var ids=s.studio.pinned
                        if ids.contains(v.id){ids.removeAll{$0==v.id}}else{ids.append(v.id)}
                        s.studio.pinned=ids
                    }label:{HStack{Glyph(s.studio.pinned.contains(v.id) ? "pin.fill":"pin",14);Text(v.label(s.en));Spacer()}.frame(height:40)}
                }
                ForEach(Array(s.serviceGroups.enumerated()),id:\.element.id){i,g in
                    HStack{
                        if let k=g.room{
                            Button{s.push(.layout(k))}label:{HStack{Text(g.title(s.en));Glyph("chevron.right",10);Spacer()}.frame(height:40)}
                        }else {Text(g.title(s.en));Spacer()}
                        IconKey("arrow.up",s.tr("上移","Move up"),14){move(i,-1)}.opacity(i==0 ? 0:1)
                        IconKey("arrow.down",s.tr("下移","Move down"),14){move(i,1)}.opacity(i==s.serviceGroups.count-1 ? 0:1)
                    }
                }
            }
        }.frame(maxHeight:.infinity)
    }
}
