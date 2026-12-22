import SwiftUI

struct Viewing:Codable,Equatable,Identifiable {
    var id=UUID()
    var date:Date
    var stars:Int
    var note:String
    var marker:String
    var with:String
}
struct WorkReview:Codable,Equatable {
    var by=""
    var status=0
    var favorite=false
    var stars=0
    var past=[Viewing]()
}
extension Item {
    var shelfNumber:Int{done ? 1:stage==2 ? 2:0}
    func wishMoved(to shelf:Int,at time:Date)->Item{
        var m=self
        m.done=shelf==1;m.stage=[0,3,2][shelf]
        m.completed=m.done ? time:nil;m.releasedAt=shelf==2 ? time:nil
        return m
    }
    var workInfo:WorkReview{
        review ?? WorkReview(status:done ? 2:(file?.marker.isEmpty==false ? 1:0))
    }
    func replay(at when:Date)->Item{
        var m=self,r=workInfo
        guard file?.desk.isMedia==true,r.status==2 else{return self}
        r.past.append(Viewing(date:completed ?? date,stars:r.stars,note:file?.note ?? "",marker:file?.marker ?? "",with:person))
        r.status=1;r.stars=0;m.review=r
        m.completed=nil;m.done=false;m.person="";m.file?.marker="";m.file?.note="";m.date=when
        return m
    }
}
struct WishesHome:View {
    @EnvironmentObject var s:Store
    @State var shelf=0
    @State var adding=false
    @State var title=""
    @State var buy=true
    @State var price=""
    @State var expanded:UUID?
    @State var previous:Item?
    @State var moved:Item?
    @FocusState var focused:Bool
    var valid:Bool{!title.clean.isEmpty && (!buy || price.clean.isEmpty || validPrice(price) != nil)}
    func create(){
        guard valid else{return}
        let m=Item(kind:.wish,text:title.clean,date:s.now,mine:true,cents:buy ? validPrice(price):nil,file:Detail(desk:buy ? "buy":"try"))
        s.commitTool(m)
        if !s.storageFailed{adding=false;shelf=0;expanded=nil;title="";price="";previous=nil;moved=nil}
    }
    var body:some View{
        let rows=s.records(.wish).filter{$0.shelfNumber==shelf}.sorted{($0.completed ?? $0.releasedAt ?? $0.date)>($1.completed ?? $1.releasedAt ?? $1.date)}
        VStack(spacing:4){
            ChoiceBar(options:s.en ? ["Wants","Realized","Let go"]:["想要","实现了","放下了"],index:$shelf,equalWidth:true)
            if adding {
                HStack{
                    Button(buy ? s.tr("想买","Buy"):s.tr("想做","Do")){buy.toggle()}.font(.callout).frame(height:44)
                    TextField(s.tr("新心愿","New wish"),text:$title).focused($focused).onSubmit(create)
                    if buy {TextField("¥",text:$price).multilineTextAlignment(.trailing).frame(width:67).onSubmit(create)}
                    IconKey("checkmark",s.tr("添加","Save"),15){create()}.disabled(!valid).opacity(valid ? 1:0.3)
                }.textFieldStyle(.plain).padding(.leading,12).background(Color.fog,in:RoundedRectangle(cornerRadius:12))
            }
            ScrollView{
                LazyVStack(alignment:.leading,spacing:0){
                    ForEach([true,false],id:\.self){b in
                        let group=rows.filter{($0.file?.desk=="buy")==b}
                        if !group.isEmpty{
                            Text(b ? s.tr("想买","To buy"):s.tr("想做","To do")).font(.caption).foregroundStyle(Color.sub).padding(.top,22).padding(.bottom,5)
                            ForEach(group){m in wish(m,b)}
                        }
                    }
                    if rows.isEmpty && !adding{EmptyMark()}
                }
            }
            if let previous,let moved,s.item(moved.id)==moved {
                Button{ s.saveRecord(previous);shelf=previous.shelfNumber;self.previous=nil;self.moved=nil }label:{
                    Label(moved.stateLabel(s.en)+"   "+s.tr("撤销","Undo"),systemImage:"arrow.uturn.backward")
                }.font(.callout).frame(height:44)
            }
        }.portalHeader(icon:adding ? "xmark":"plus",label:s.tr("新心愿","New wish")){adding.toggle();focused=adding}
         .onChange(of:shelf){_,_ in expanded=nil}
    }
    func wish(_ m:Item,_ b:Bool)->some View{
        VStack(spacing:2){
            Button{withAnimation(.easeOut(duration:0.16)){expanded=expanded==m.id ? nil:m.id}}label:{
                HStack(spacing:11){
                    VStack(alignment:.leading,spacing:3){
                        Text(m.display(s.en)).font(.system(size:14,weight:.medium)).multilineTextAlignment(.leading)
                        Text(shortDate(m.completed ?? m.releasedAt ?? m.date,s.en)).font(.caption).foregroundStyle(Color.sub)
                    }
                    Spacer()
                    if let p=m.cents{Text("¥"+money(p)).monospacedDigit()}
                    Glyph(expanded==m.id ? "chevron.up":"chevron.down",11)
                }.frame(minHeight:60)
            }.modifier(Portable(item:m))
            if expanded==m.id {
                if let note=m.file?.note,!note.isEmpty {Text(note).frame(maxWidth:.infinity,alignment:.leading).font(.callout)}
                HStack{
                    IconKey("pencil",s.tr("编辑","Edit"),15){s.editRecord(m)}
                    ForEach([0,1,2],id:\.self){k in
                        if k != shelf {
                            ChipButton([s.tr("放回","Restore"),b ? s.tr("买到了","Bought"):s.tr("做到了","Done"),s.tr("放下","Let go")][k]){
                                let changed=m.wishMoved(to:k,at:s.now)
                                previous=m;moved=changed;s.saveRecord(changed);expanded=nil
                            }
                        }
                    }
                }.padding(.bottom,9)
            }
        }
    }
}

struct MediaHome:View {
    @EnvironmentObject var s:Store
    var initial:Item?
    @State var category=1
    @State var collection=false
    @State var all=false
    @State var add=false
    @State var name=""
    @State var chosen:UUID?
    @State var find=""
    @FocusState var writing:Bool
    let keys=["reading","film","music"]
    var key:String{keys[category]}
    var rows:[Item]{s.book.entries.filter{m in
        guard let k=m.file?.desk,k.isMedia else{return false}
        return collection ? m.workInfo.favorite:k==key
    }.sorted{$0.date>$1.date}}
    func pick(_ m:Item){
        category=keys.firstIndex(of:m.file?.desk ?? "") ?? 0
        chosen=m.id;s.mediaFocus[key]=m.id;s.familySelection["media"]=category
        all=false;collection=false;find="";add=false
    }
    func create(){
        guard !name.clean.isEmpty else{return}
        let existing=s.book.entries.first{$0.file?.desk==key && $0.text.folded==name.clean.folded}
        let m=existing ?? Item(kind:.note,text:name.clean,date:s.now,mine:true,file:Detail(desk:key),review:WorkReview())
        if existing==nil{s.commitTool(m)}
        name="";pick(m)
    }
    var body:some View{
        let items=rows
        VStack(spacing:7){
            if collection {
                HStack{Text(s.tr("我的收藏","My collection")).font(.headline);Spacer()}.frame(height:44)
            }else{
                ChoiceBar(options:s.en ? ["Books","Films","Music"]:["书","电影","音乐"],index:Binding(get:{category},set:{i in
                    category=i;chosen=s.mediaFocus[key];s.familySelection["media"]=i;find="";add=false;all=false
                }),equalWidth:true,again:{all.toggle()})
            }
            if add && !collection {
                HStack{
                    TextField(s.tr("作品名","Title"),text:$name).textFieldStyle(.plain).focused($writing).onSubmit(create)
                    IconKey("checkmark",s.tr("添加","Add"),15){create()}.disabled(name.clean.isEmpty)
                }.padding(.leading,12).background(Color.fog,in:RoundedRectangle(cornerRadius:12))
            }
            if all || collection || items.isEmpty {
                if !items.isEmpty{SearchLine(find:$find)}
                ScrollView{
                    LazyVStack(spacing:0){
                        ForEach(items.filter{find.clean.isEmpty || $0.searchKey.localizedCaseInsensitiveContains(find.clean)}){row in
                            Button{pick(row)}label:{
                                HStack{
                                    VStack(alignment:.leading,spacing:4){
                                        Text(row.display(s.en)).fontWeight(.medium)
                                        Text([row.desk?.title(s.en) ?? "",row.workInfo.by].joined(separator:"  ")).font(.caption).foregroundStyle(Color.sub)
                                    }
                                    Spacer()
                                    if row.workInfo.stars>0 {Text(String(repeating:"★",count:min(row.workInfo.stars,5))).font(.caption)}
                                }.frame(minHeight:59)
                            }.modifier(Portable(item:row))
                        }
                        if items.isEmpty {EmptyMark()}
                    }
                }
            }else if let m=items.first(where:{$0.id==chosen}) ?? items.first{
                WorkPage(work:m).id(m.id)
            }
            if !collection{
                HStack{
                    IconKey(all ? "rectangle.portrait":"list.bullet",s.tr("全部作品","All titles"),16){all.toggle();find=""}
                    Spacer()
                    IconKey(add ? "xmark":"plus",s.tr("新增作品","New title"),17){add.toggle();writing=add}
                }
            }
        }.portalHeader(icon:collection ? "bookmark.fill":"bookmark",label:s.tr("我的收藏","Favorites")){collection.toggle();all=false;find=""}
        .onAppear{
            if let initial {pick(initial)}else{category=min(2,max(0,s.familySelection["media"] ?? 1));chosen=s.mediaFocus[key]}
        }
    }
}
struct WorkPage:View{
    @EnvironmentObject var s:Store
    let work:Item
    @State var more=false
    @State var history=false
    @State var discard=false
    var media:String{work.file?.desk ?? "reading"}
    var verb:String{media=="reading" ? "读":media=="film" ? "看":"听"}
    var english:String{media=="reading" ? "Read":media=="film" ? "Watch":"Listen"}
    var statuses:[String]{s.en ? ["Want to "+english.lowercased(),media=="reading" ? "Reading":media=="film" ? "Watching":"Listening","Finished"]:["想"+verb,"在"+verb,verb+"过"]}
    func change(_ action:(inout Item,inout WorkReview)->Void){
        guard var m=s.item(work.id) else{return}
        var r=m.workInfo;action(&m,&r);m.review=r;s.saveRecord(m)
    }
    func field(_ path:WritableKeyPath<Detail,String>)->Binding<String>{
        Binding(get:{work.file?[keyPath:path] ?? ""},set:{value in change{m,_ in m.file?[keyPath:path]=value}})
    }
    var body:some View{
        let review=work.workInfo
        ScrollView {
            VStack(alignment:.leading,spacing:14){
                HStack(spacing:20){
                    if let photo=work.file?.photo{Thumbnail(path:photo,fit:true).frame(width:90,height:122)}
                    else {
                        VStack(alignment:.leading){
                            Text(work.display(s.en)).lineLimit(3).font(.system(size:16,weight:.regular,design:.serif))
                            Spacer()
                            Glyph(work.desk?.symbol ?? "book",16)
                        }.padding(10).foregroundStyle(Color.white).frame(width:92,height:media=="music" ? 92:122,alignment:.leading).background(Color.ink)
                    }
                    VStack(alignment:.leading,spacing:6){
                        Button{more.toggle()}label:{Text(work.display(s.en)).font(.system(size:19,weight:.semibold)).multilineTextAlignment(.leading)}
                        TextField(s.tr("创作者与年份","Creator and year"),text:Binding(get:{review.by},set:{new in change{_,r in r.by=new}})).textFieldStyle(.plain).font(.caption).foregroundStyle(Color.sub)
                        Button{change{_,r in r.favorite.toggle()}}label:{
                            Label(review.favorite ? s.tr("已收藏","Saved"):s.tr("收藏","Save"),systemImage:review.favorite ? "bookmark.fill":"bookmark")
                        }.font(.caption).frame(height:36)
                    }
                    Spacer()
                }.padding(.vertical,14)
                HStack(spacing:6){ForEach(0..<3,id:\.self){i in
                    ChipButton(statuses[i],review.status==i){
                        change{m,r in r.status=i;m.done=i==2;m.completed=m.done ? (m.completed ?? s.now):nil}
                    }
                }}
                HStack(spacing:0){
                    Text(s.tr("我的评分","Rating")).fontWeight(.medium);Spacer()
                    ForEach(1...5,id:\.self){i in
                        IconKey(review.stars>=i ? "star.fill":"star",s.tr("\(i) 星","\(i) stars"),18){
                            change{_,r in r.stars=r.stars==i ? 0:i}
                        }.accessibilityAddTraits(review.stars>=i ? .isSelected:[])
                    }
                }
                Text(s.tr("短评","Review")).fontWeight(.medium)
                TextField(s.tr("写几句","A few words"),text:field(\.note),axis:.vertical).lineLimit(3...9).textFieldStyle(.plain).lineSpacing(4)
                HStack{
                    Button{more.toggle()}label:{
                        Text(work.file?.marker.isEmpty==false ? (work.file?.marker ?? ""):s.tr("第 \(review.past.count+1) 次"+verb,"Session \(review.past.count+1)")).font(.callout)
                        Glyph("chevron.down",10)
                    }
                    Spacer()
                    if !review.past.isEmpty {Button(s.tr("往期短评","Past notes")){history.toggle()}.font(.caption)}
                    if review.status==2 {
                        Button(s.tr("再"+verb+"一次",english+" again")){
                            if let latest=s.item(work.id){s.saveRecord(latest.replay(at:s.now));history=true}
                        }.font(.callout)
                    }
                }.frame(minHeight:36)
                if more{
                    PaperField(media=="reading" ? s.tr("页码","Page"):s.tr("时间点","Timestamp"),field(\.marker))
                    PaperField(s.tr("和谁","With"),Binding(get:{work.person},set:{value in change{m,_ in m.person=value}}))
                    HStack{
                        IconKey("link",s.tr("关联","Links"),16){s.push(.screen(.related(work.id)))}
                        Spacer()
                        Button(s.tr("编辑详情","Edit details")){s.push(.entry(media,work.id,nil))}
                    }
                }
                if history {
                    ForEach(review.past.reversed()){p in
                        VStack(alignment:.leading,spacing:7){
                            Text([shortDate(p.date,s.en),p.with,p.marker,String(repeating:"★",count:max(0,min(5,p.stars)))].filter{!$0.isEmpty}.joined(separator:"   ")).font(.caption).foregroundStyle(Color.sub)
                            Text(p.note).fixedSize(horizontal:false,vertical:true)
                        }.padding(.vertical,4)
                    }
                }
            }
        }
    }
}
