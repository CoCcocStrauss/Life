import SwiftUI

struct DiaryHome:View{
    @EnvironmentObject var s:Store
    @State var day=Date()
    @State var text=""
    @State var insert=false
    @State var archive=false
    @State var links=[UUID]()
    @FocusState var focused:Bool
    func load(_ d:Date){day=d;text=s.studio.drafts?[ymd(d)] ?? "";links=[]}
    func keep(){s.setDiary(text,day:day)}
    var body:some View{
        let list=s.book.entries.filter{$0.kind == .journal && (archive || sameDay($0.date,day))}
        VStack{
            if !archive{
                HStack{
                    IconKey("chevron.left",s.tr("前一天","Previous"),13){keep();load(shiftDay(day,-1))}
                    Spacer()
                    PaperDate(date:Binding(get:{day},set:{keep();load($0)}),timed:false)
                    Spacer()
                    IconKey("chevron.right",s.tr("后一天","Next"),13){keep();load(shiftDay(day,1))}
                }
                TextField(s.tr("今天","Today"),text:$text,axis:.vertical).textFieldStyle(.plain).focused($focused).lineLimit(6...12).font(.system(size:16)).lineSpacing(6).padding(.vertical,14)
                HStack{
                    IconKey("paperclip",s.tr("当天记录","From today")){insert.toggle()}
                    Spacer()
                    IconKey("checkmark",s.tr("保存","Save")){
                        let row=Item(kind:.journal,text:text.clean,date:day,mine:true,tied:links)
                        s.commitTool(row)
                        if !s.storageFailed{text="";keep();links=[];insert=false;focused=false}
                    }.disabled(text.clean.isEmpty)
                }
            }
            ScrollView{
                if insert && !archive{
                    ForEach(s.book.entries.filter{sameDay($0.date,day) && [.task,.outfit,.people,.places,.clips].contains($0.kind) && !$0.hidden && $0.privateNote != true}){row in
                        Button{if !links.contains(row.id){text += (text.isEmpty ? "":"\n")+row.display(s.en);links.append(row.id)}}label:{
                            Label(row.display(s.en),systemImage:links.contains(row.id) ? "checkmark":row.kind.icon).frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                        }
                    }
                }
                ForEach(list.reversed()){row in
                    Button{s.editRecord(row)}label:{
                        VStack(alignment:.leading,spacing:8){
                            Text(row.date.formatted(date:.abbreviated,time:.shortened)).font(.caption).foregroundStyle(Color.sub)
                            Text(row.display(s.en)).lineSpacing(5).multilineTextAlignment(.leading)
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,10)
                    }
                }
            }
        }.portalHeader(icon:archive ? "pencil":"clock.arrow.circlepath",label:s.tr("其他日记","Other days")){archive.toggle()}
        .onAppear{load(day);focused=true}.onDisappear{keep()}
    }
}
extension Store{
    func setDiary(_ text:String,day:Date){
        var drafts=studio.drafts ?? [:];drafts[ymd(day)]=text.clean.isEmpty ? nil:text
        if (studio.drafts ?? [:]) != drafts{studio.drafts=drafts}
    }
}
struct OptionNotes:Codable,Equatable{
    var name=""
    var benefit=""
    var cost=""
    var later=""
}
struct DecisionHome:View {
    @EnvironmentObject var s:Store
    @State var selected:UUID?
    @State var choice=0
    @State var name=""
    @State var options=[OptionNotes(),OptionNotes()]
    @State var when=shiftDay(Date(),30)
    @State var reflection=""
    @State var adding=false
    var decisions:[Item]{s.records(.pages).filter{$0.file?.desk=="decision"}}
    var current:Item?{adding ? nil:decisions.first{$0.id==selected} ?? decisions.first}
    func load(_ m:Item?){
        choice=0;selected=m?.id;name=m?.text ?? "";options=m?.options ?? [OptionNotes(),OptionNotes()]
        if options.count<2{options.append(OptionNotes())}
        when=m?.due ?? shiftDay(s.now,30);reflection=""
    }
    func save(_ decide:Bool){
        var m=current ?? Item(kind:.pages,text:"",date:s.now,mine:true,file:Detail(desk:"decision"))
        m.text=name.clean;m.options=options;m.done=decide;m.stage=decide ? choice:nil;m.due=decide ? when:nil;m.completed=decide ? s.now:nil
        s.commitTool(m);adding=false;selected=m.id
    }
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:14){
                if let m=current,m.done{
                    Text(m.text).font(.title3)
                    let opt=options[min(options.count-1,max(0,m.stage ?? 0))]
                    Text(opt.name).font(.headline)
                    if let due=m.due{Text(shortDate(due,s.en)).font(.caption)}
                    if m.file?.note.isEmpty != false {
                        TextField(s.tr("现在怎么想","How do you feel now?"),text:$reflection,axis:.vertical).lineLimit(4...8).textFieldStyle(.plain)
                        MainKey(name:s.tr("回看当初","Look back"),ok:!reflection.clean.isEmpty){s.update(m.id){$0.file?.note=reflection}}
                    }else{
                        Text(m.file?.note ?? "");Text(opt.benefit);Text(opt.cost);Text(opt.later)
                    }
                    Button(s.tr("重新考虑","Reopen")){save(false)}
                }else{
                    PaperTitle(hint:s.tr("正在犹豫什么","What’s on your mind?"),text:$name)
                    ChoiceBar(options:options.indices.map{options[$0].name.clean.isEmpty ? ($0==0 ? "A":"B"):options[$0].name},index:$choice,equalWidth:true)
                    PaperField(s.tr("选项","Option"),$options[choice].name)
                    PaperField(s.tr("最想得到","Benefit"),$options[choice].benefit,4)
                    PaperField(s.tr("愿意付出","Cost"),$options[choice].cost,4)
                    PaperField(s.tr("以后再问","Ask later"),$options[choice].later,4)
                    PaperRow(s.tr("复盘","Review")){PaperDate(date:$when,timed:false)}
                    HStack{
                        ChipButton(s.tr("先留着","Save draft")){save(false)}.disabled(name.clean.isEmpty)
                        ChipButton(s.tr("选这个","Choose"),true){save(true)}.disabled(name.clean.isEmpty || options[choice].name.clean.isEmpty)
                    }
                }
                ForEach(decisions){m in
                    Button{adding=false;load(m)}label:{
                        HStack{Text(m.text);Spacer();Glyph(m.done ? "checkmark":"ellipsis",14)}.frame(minHeight:44)
                    }
                }
            }
        }.onAppear{load(current)}.portalHeader(icon:"plus",label:s.tr("新决定","New")){adding=true;load(nil)}
    }
}
struct LetterHome:View{
    @EnvironmentObject var s:Store
    @State var date=shiftDay(Date(),90)
    @State var note=""
    @State var opened:UUID?
    @State var composing=false
    var body:some View{
        let letters=s.records(.pages).filter{$0.file?.desk=="letter"}
        ScrollView{
            VStack(alignment:.leading,spacing:15){
                if composing || letters.isEmpty{
                    PaperRow(s.tr("拆信日","Open on")){PaperDate(date:$date,timed:false)}
                    TextField(s.tr("给未来的我","Dear future me"),text:$note,axis:.vertical).lineLimit(8...16).textFieldStyle(.plain).lineSpacing(6)
                    MainKey(name:s.tr("封好","Seal"),ok:!note.clean.isEmpty && dayStart(date)>=dayStart(s.now)){
                        s.commitTool(Item(kind:.pages,text:"给未来的信",english:"To my future self",date:s.now,mine:true,file:Detail(desk:"letter",note:note),restricted:true,due:dayStart(date)))
                        composing=false;note="";s.studio.letterDraft=nil
                    }
                }
                ForEach(letters){m in
                    let ready=(m.due ?? m.date)<=s.now
                    Button{opened=opened==m.id ? nil:m.id}label:{
                        HStack{Glyph(ready ? "envelope.open":"envelope");Text(shortDate(m.due ?? m.date,s.en));Spacer();if !ready{Glyph("lock",13)}}.frame(height:54)
                    }.disabled(!ready)
                    if ready && opened==m.id{Text(m.file?.note.isEmpty==false ? m.file?.note ?? "":m.text).lineSpacing(6)}
                }
            }
        }.onAppear{note=s.studio.letterDraft ?? "";composing = !note.isEmpty}.onDisappear{s.studio.letterDraft=note.clean.isEmpty ? nil:note}
          .portalHeader(icon:"square.and.pencil",label:s.tr("写信","Write")){composing.toggle()}
    }
}
struct LessonHome:View{
    @EnvironmentObject var s:Store
    @State var text=""
    @State var cue=""
    @State var find=""
    var body:some View{
        VStack{
            TextField(s.tr("下次记得","Remember next time"),text:$text,axis:.vertical).lineLimit(2...5).padField()
            PaperField(s.tr("遇到","When"),$cue)
            MainKey(name:s.tr("记住","Save"),ok:!text.clean.isEmpty){
                s.commitTool(Item(kind:.pages,text:text.clean,date:s.now,mine:true,file:Detail(desk:"lesson",tag:cue.clean)))
                text="";cue=""
            }
            SearchLine(find:$find).padding(.top,16)
            ScrollView{ForEach(s.records(.pages).filter{$0.file?.desk=="lesson" && (find.clean.isEmpty || $0.searchKey.localizedCaseInsensitiveContains(find.clean))}){m in CabinetRow(m:m)}}
        }.portalHeader(icon:"plus",label:s.tr("详细记录","Details")){s.push(.entry("lesson",nil,nil))}
    }
}
struct TripHome:View{
    @EnvironmentObject var s:Store
    @State var day=Date()
    @State var title=""
    @State var places=false
    var body:some View{
        let trips=s.records(.places).filter{$0.file?.desk=="trip"}.sorted{($0.due ?? $0.date)<($1.due ?? $1.date)}
        let plan=trips.filter{sameDay($0.due ?? $0.date,day)}
        VStack{
            HStack{
                IconKey("chevron.left",s.tr("前一天","Previous"),14){day=shiftDay(day,-1)}
                Spacer();PaperDate(date:$day,timed:false);Spacer()
                IconKey("chevron.right",s.tr("后一天","Next"),14){day=shiftDay(day,1)}
            }
            HStack{
                TextField(s.tr("行程","Add a stop"),text:$title).padField().onSubmit{add(title)}
                IconKey("mappin",s.tr("地点簿","Places"),17){places.toggle()}
                IconKey("checkmark",s.tr("保存","Save"),16){add(title)}.disabled(title.clean.isEmpty)
            }
            ScrollView{
                if places{
                    ForEach(s.records(.places).filter{$0.file?.desk != "trip"}){p in
                        Button{add(p.display(s.en),link:p.id);places=false}label:{Text(p.display(s.en)).frame(maxWidth:.infinity,minHeight:44,alignment:.leading)}
                    }
                }
                ForEach(plan){m in CabinetRow(m:m)}
                let charges=s.book.entries.filter{$0.kind == .expense && sameDay($0.date,day) && ["旅行","travel","trip"].contains($0.file?.tag.lowercased() ?? "")}
                if !charges.isEmpty {Text(s.tr("当日旅行开销 ¥","Travel expenses ¥")+money(charges.compactMap(\.cents).reduce(0,+)))}
                ForEach(trips.filter{!sameDay($0.due ?? $0.date,day)}){m in
                    Button{day=m.due ?? m.date}label:{HStack{Text(shortDate(m.due ?? m.date,s.en));Spacer();Text(m.display(s.en))}.font(.callout).frame(height:40)}
                }
            }
        }.portalHeader(icon:"plus",label:s.tr("新增行程","Detailed stop")){s.push(.entry("trip",nil,nil))}
    }
    func add(_ v:String,link:UUID?=nil){
        guard !v.clean.isEmpty else{return}
        s.commitTool(Item(kind:.places,text:v.clean,date:day,mine:true,link:link,file:Detail(desk:"trip"),due:day))
        title=""
    }
}
