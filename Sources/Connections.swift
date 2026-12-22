import SwiftUI

extension Store {
    func related(_ m:Item)->[Item]{
        let direct=Set([m.link,m.reference,m.replyTo].compactMap{$0}+(m.tied ?? [])+(m.receipt?.targets ?? []))
        return book.entries.filter{a in a.id != m.id && (direct.contains(a.id) || a.link==m.id || a.reference==m.id || a.replyTo==m.id || a.tied?.contains(m.id)==true || a.receipt?.targets.contains(m.id)==true)}
    }
    func toggleLink(_ a:UUID,_ b:UUID){
        guard a != b,item(a) != nil,item(b) != nil else{return}
        if item(b)?.tied?.contains(a)==true{update(b){$0.tied?.removeAll{$0==a}};return}
        update(a){m in
            var ids=m.tied ?? []
            if ids.contains(b){ids.removeAll{$0==b}}else{ids.append(b)}
            m.tied=ids
        }
    }
    func take(_ id:UUID,to target:Int){
        guard let m=item(id) else{return}
        if target==3{push(.screen(.related(id)));return}
        if target==0 && m.kind == .task {push(.task(m.id));return}
        if target==0,let saved=tasks.first(where:{$0.link==id}){push(.task(saved.id));return}
        push(.screen(.transfer(id,target)))
    }
}
struct Portable:ViewModifier{
    @EnvironmentObject var s:Store
    let item:Item
    func body(content:Content)->some View{
        content
            .draggable(s.dragKey+item.id.uuidString){
                Text(item.display(s.en).brief(29)).lineLimit(1).font(.system(size:13)).padding(.horizontal,14).padding(.vertical,10).foregroundStyle(.white).background(Color.ink,in:Capsule())
            }
            .contextMenu{
                Button{s.push(.screen(.related(item.id)))}label:{Label(s.tr("来源与关联","Connections"),systemImage:"link")}
                Button{s.take(item.id,to:0)}label:{Label(s.tr("待办","Task"),systemImage:"checkmark.circle")}
                Button{s.take(item.id,to:1)}label:{Label(s.tr("存到门户","Keep in Portal"),systemImage:"square.grid.2x2")}
                Button{s.update(item.id){$0.saved.toggle()}}label:{Label(s.tr("收藏","Bookmark"),systemImage:item.saved ? "bookmark.fill":"bookmark")}
            }
    }
}
struct LinksPage:View{
    @EnvironmentObject var s:Store
    let id:UUID
    var body:some View{
        ScrollView{
            if let m=s.item(id){
                VStack(alignment:.leading,spacing:10){
                    Text(m.display(s.en)).lineSpacing(4).fixedSize(horizontal:false,vertical:true).padding(.bottom,7)
                    HStack{
                        Text(shortDate(m.date,s.en)).font(.caption).foregroundStyle(Color.sub)
                        Spacer()
                        if m.kind != .chat{IconKey("square.and.pencil",s.tr("编辑","Edit")){s.editRecord(m)}}
                        IconKey("link.badge.plus",s.tr("关联到","Link to")){s.push(.screen(.link(id)))}
                    }
                    Divider()
                    HStack(spacing:0){
                        ForEach([0,1,2,4],id:\.self){i in
                            Button{s.take(id,to:i)}label:{
                                VStack(spacing:8){
                                    Glyph(["checkmark.circle","square.grid.2x2","arrow.2.squarepath","","flag"][i],17)
                                    Text(carryName(i,s.en)).font(.caption)
                                }.frame(maxWidth:.infinity,minHeight:54)
                            }
                        }
                    }
                    Divider()
                    if m.kind == .expense || m.visitState == .met {AtlasInferredLinks(record:m)}
                    ForEach(s.related(m)){other in
                        Button{s.push(.screen(.related(other.id)))}label:{
                            HStack{Glyph(other.kind.icon,16);Text(other.display(s.en)).lineLimit(2);Spacer();Text(shortDate(other.date,s.en)).font(.caption);Glyph("chevron.right",10)}.frame(minHeight:40)
                        }
                    }
                }
            }
        }
    }
}
struct LinkPicker:View{
    @EnvironmentObject var s:Store
    let id:UUID
    @State var query=""
    var body:some View{
        VStack{
            SearchLine(find:$query)
            ScrollView{
                let list=s.book.entries.reversed().filter{$0.id != id && $0.kind != .chat && $0.special==nil && (query.isEmpty || $0.searchKey.localizedCaseInsensitiveContains(query))}
                LazyVStack{
                    ForEach(list){m in
                        let linked=m.tied?.contains(id)==true || s.item(id)?.tied?.contains(m.id)==true
                        Button{s.toggleLink(id,m.id)}label:{
                            HStack{Glyph(m.kind.icon,15);Text(m.display(s.en)).lineLimit(2);Spacer();Glyph(linked ? "checkmark.circle.fill":"circle",16)}.frame(minHeight:45)
                        }
                        Divider()
                    }
                }
            }
        }
    }
}
func carryName(_ i:Int,_ en:Bool)->String{
    (en ? ["Task","Portal","Quote","Source","Track"]:["待办","门户","引用","来源","主线"])[i]
}
struct CarryEditor:View{
    @EnvironmentObject var s:Store
    let item:Item
    let target:Int
    @State var name:String
    @State var lane:UUID?
    @State var type=0
    @State var schedule=false
    @State var when=Date()
    init(item:Item,target:Int,en:Bool){
        self.item=item;self.target=target
        _name=State(initialValue:target==2 ? "":item.display(en))
        _lane=State(initialValue:item.track)
    }
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:14){
                Text(item.display(s.en)).lineSpacing(4).lineLimit(6).foregroundStyle(Color.sub)
                if target==1 {
                    Picker("",selection:$type){
                        Text(s.tr("心愿","Wish")).tag(0);Text(s.tr("收藏","Save")).tag(1);Text(s.tr("地点","Place")).tag(2)
                    }.pickerStyle(.segmented).labelsHidden()
                }
                if target != 4{TextField(s.tr("内容","Text"),text:$name,axis:.vertical).padField()}
                if target==0{
                    Toggle(s.tr("安排日期","Schedule"),isOn:$schedule).toggleStyle(.switch)
                    if schedule{DatePicker("",selection:$when,displayedComponents:.date).labelsHidden().datePickerStyle(.compact)}
                }
                TrackChoice(id:$lane)
                MainKey(name:target==4 ? s.tr("关联主线","Assign track"):s.tr("保存","Save"),ok:target==4 ? lane != nil:!name.clean.isEmpty){commit()}
            }
        }
    }
    func commit(){
        if target==4{s.update(item.id){$0.track=lane};s.back();return}
        let kind:Kind=target==0 ? .task:target==2 ? .memory:[Kind.wish,.clips,.places][type]
        if let existing=s.book.entries.first(where:{$0.kind==kind && $0.link==item.id && kind != .memory}){s.back();s.editRecord(existing);return}
        var row=Item(kind:kind,text:name.clean,mine:true,link:item.id,track:lane)
        if target==1 {row.file=Detail(desk:["try","board","go"][type])}
        if target==0 {row.unscheduled = !schedule;row.planned=schedule ? when:nil}
        if item.confidential || item.kind == .chat {row.restricted=true}
        s.add(row);s.back();s.didCommit(row,isNew:true)
    }
}
struct FindPage:View{
    @EnvironmentObject var s:Store
    @State var query=""
    var body:some View{
        VStack{
            SearchLine(find:$query)
            let q=query.clean
            ScrollView{
                LazyVStack(spacing:0){
                    if let draft=s.shortWord(q){
                        Line5(icon:"arrow.turn.down.right",text:s.wordName(draft),value:draft.text){
                            s.tab=0;s.panel=nil;s.composer=q;s.reviewWord(draft)
                        }
                    }
                    if q.isEmpty || "书影音豆花 电影 books music film".localizedCaseInsensitiveContains(q){Line5(icon:"books.vertical",text:s.tr("书影音","Media")){s.push(.screen(.family("media")))}}
                    if q.isEmpty || "健康管理 health plans".localizedCaseInsensitiveContains(q){Line5(icon:"target",text:s.tr("健康管理","Plans")){s.push(.screen(.health))}}
                    ForEach(s.studio.tools.filter{q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || $0.alias.localizedCaseInsensitiveContains(q)}){tool in
                        Line5(icon:"rectangle.3.group",text:tool.name){s.push(.screen(.custom(tool.id)))}
                    }
                    if !q.isEmpty{
                        ForEach(s.names.filter{$0.localizedCaseInsensitiveContains(q)},id:\.self){name in
                            Line5(icon:"person",text:name){s.push(.person(name))}
                        }
                        ForEach(Desk.all.filter{($0.cn+" "+$0.english).localizedCaseInsensitiveContains(q)}){d in
                            Line5(icon:d.symbol,text:d.title(s.en)){s.openTool(d)}
                        }
                        ForEach(s.book.entries.reversed().filter{$0.kind != .chat && $0.file?.desk != "therapy" && $0.file?.desk != "letter" && $0.privateNote != true && $0.searchKey.localizedCaseInsensitiveContains(q)}){m in CabinetRow(m:m)}
                    }else{
                        ForEach(s.serviceGroups){g in if let k=g.room{Line5(icon:k.areaSymbol,text:k.serviceTitle(s.en)){s.push(.section(k))}}}
                    }
                }
            }
        }
    }
}

struct AtlasInferredLinks:View {
    @EnvironmentObject var s:Store
    let record:Item
    var candidates:[AtlasRow] {
        guard !record.hidden else{return []}
        let index=AtlasIndex(s.book.entries,now:s.now)
        let bills=record.kind == .expense ? [record] : index.entries.filter{$0.kind == .expense && sameDay($0.date,record.date)}
        return bills.compactMap {bill in
            guard let match=index.matches(bill).first,match.evidence == .inferred,
                  record.kind == .expense || match.visit.id==record.id else{return nil}
            return AtlasRow(item:bill,match:match,value:Double(bill.cents ?? 0),date:bill.date)
        }
    }
    var body:some View{
        ForEach(candidates){row in
            if let meet=row.match?.visit {
                let other=record.kind == .expense ? meet:row.item
                HStack(spacing:7){
                    Button{s.push(.screen(.related(other.id)))}label:{
                        VStack(alignment:.leading,spacing:4){
                            Text(other.display(s.en)).lineLimit(1)
                            Text(s.tr("自动匹配","Auto match")).font(.system(size:12)).foregroundStyle(Color.sub)
                        }
                    }
                    Spacer()
                    IconKey("xmark",s.tr("排除","Exclude"),13){s.reviewAtlas(row,accept:false)}
                    IconKey("checkmark",s.tr("确认关联","Link"),14){s.reviewAtlas(row,accept:true)}
                }
            }
        }
    }
}
