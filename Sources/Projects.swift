import SwiftUI

struct ProjectDoors:View{
    @EnvironmentObject var s:Store
    var body:some View{
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:0),count:4),spacing:10){
            if s.live.contains(where:{$0.icon=="briefcase"}){
                tile("briefcase",s.tr("申请追踪","Applications")){s.push(.list(.application))}
            }
            tile("suitcase",s.tr("旅行筹备","Trips")){s.openTool(.named("trip"))}
            ForEach(s.activeTools){w in tile("rectangle.3.group",w.name){s.push(.screen(.custom(w.id)))}.contextMenu{
                Button(s.tr("新增","Add")){s.push(.screen(.customEntry(w.id,nil,"")))}
                Button(s.tr("编辑工具","Edit tool")){s.push(.screen(.builder(w.id,[])))}
            }}
            tile("plus.square.dashed",s.tr("自建工具","Build")){s.push(.screen(.builder(nil,[])))}
        }
    }
    func tile(_ icon:String,_ title:String,_ action:@escaping ()->Void)->some View{
        Button(action:action){ToolFace(icon,title)}
    }
}
struct ProjectIndex:View{
    @EnvironmentObject var s:Store
    var body:some View{
        ScrollView{
            VStack(spacing:0){
                ProjectDoors().padding(.vertical)
                Color.clear.frame(height:14)
                Line5(icon:"square.stack.3d.up",text:s.tr("从收藏整理","Build from saves")){s.push(.screen(.snippets))}
                Line5(icon:"bookmark",text:s.tr("固定查询","Pin queries")){s.push(.layout(nil))}
                ForEach(s.studio.tools){w in
                    Line5(icon:s.activeTools.contains(w) ? "rectangle.3.group":"pause.circle",text:w.name,value:s.track(w.track)?.title(s.en) ?? ""){s.push(.screen(.custom(w.id)))}
                }
            }
        }
    }
}
struct CollectPage:View{
    @EnvironmentObject var s:Store
    @State var chosen=Set<UUID>()
    var body:some View{
        let list=s.records(.clips)
        VStack{
            ScrollView{
                if list.isEmpty {EmptyMark()}
                ForEach(list){m in
                    Button{if !chosen.insert(m.id).inserted{chosen.remove(m.id)}}label:{
                        HStack(spacing:12){Glyph(chosen.contains(m.id) ? "checkmark.circle.fill":"circle",17);Text(m.display(s.en)).lineLimit(2);Spacer()}.frame(minHeight:46)
                    }
                    Color.clear.frame(height:14)
                }
            }
            MainKey(name:s.tr("自建工具","Create tool"),ok:!chosen.isEmpty){s.push(.screen(.builder(nil,Array(chosen))))}
        }
    }
}
struct ToolBuilder:View{
    @EnvironmentObject var s:Store
    let original:ProjectTool?
    let clips:[UUID]
    @State var w:ProjectTool
    @State var template=0
    @State var name=""
    @State var type=0
    @State var options=""
    init(original:ProjectTool?,clips:[UUID],en:Bool){
        self.original=original;self.clips=clips
        _w=State(initialValue:original ?? ProjectTool.preset(clips.isEmpty ? 0:2,en))
        _template=State(initialValue:clips.isEmpty ? 0:2)
    }
    var fieldsValid:Bool{
        w.fields.allSatisfy{!$0.name.clean.isEmpty && ($0.type != 5 || !$0.options.clean.isEmpty)} && Set(w.fields.map{$0.name.folded}).count==w.fields.count
    }
    func append(){
        guard !name.clean.isEmpty else{return}
        w.fields.append(FieldSpec(name:name.clean,type:type,options:options));name="";options="";type=0
    }
    func save(){
        append()
        guard fieldsValid else{s.error=s.tr("检查字段名称与选项","Check field names and options");return}
        w.name=w.name.clean;w.alias=w.alias.clean
        let words=[w.name,w.alias].filter{!$0.isEmpty}.map{$0.folded}
        guard !s.studio.tools.contains(where:{x in x.id != w.id && words.contains(where:{$0==x.name.folded || $0==x.alias.folded})}),
              !words.contains(where:{s.commandNames.contains($0)}) else{s.error=s.tr("名称或快捷词已使用","That name or shortcut is taken");return}
        if !w.fields.contains(where:{$0.id==w.dateField}){w.dateField=nil}
        s.putTool(w,from:clips)
        guard s.error==nil else{return}
        if original==nil {s.panel = .screen(.custom(w.id))}
        else{s.back()}
    }
    var body:some View{
        VStack(spacing:9){
            if original==nil{
                ToolModes(titles:s.en ? ["Viewings","Applications","Blank"]:["看房","申请","空白"],choice:$template).onChange(of:template){_,v in w=ProjectTool.preset(v,s.en)}
            }
            ScrollView{
                VStack(alignment:.leading,spacing:11){
                    PaperTitle(hint:s.tr("工具名","Tool name"),text:$w.name)
                    PaperField(s.tr("快捷词","Shortcut word"),$w.alias)
                    PaperRow(s.tr("跟随主线","Track")){
                        Menu{
                            Button(s.tr("长期保留","Always")){w.track=nil}
                            ForEach(s.tracks){t in Button(t.title(s.en)){w.track=t.id}}
                        }label:{Text(s.track(w.track)?.title(s.en) ?? s.tr("长期保留","Always"))}.menuStyle(.borderlessButton).fixedSize()
                    }
                    Text(s.tr("字段","Fields")).font(.system(size:15,weight:.semibold)).padding(.top,19).padding(.bottom,8)
                    HStack{Text(s.tr("名称","Title"));Spacer();Glyph("textformat",15)}.frame(height:32)
                    HStack{Text(s.tr("日期","Date"));Spacer();Glyph("calendar",15)}.frame(height:32)
                    ForEach($w.fields){$f in
                        VStack{
                            HStack{
                                TextField(s.tr("字段","Field"),text:$f.name).padField()
                                Text(FieldSpec.names(s.en)[f.type]).font(.caption).foregroundStyle(Color.sub)
                                if original?.fields.contains(where:{$0.id==f.id}) != true {
                                    IconKey("xmark",s.tr("去掉","Remove"),13){w.fields.removeAll{$0.id==f.id}}
                                }
                            }
                            if f.type==5{TextField(s.tr("逗号分隔","Comma separated"),text:$f.options).padField()}
                        }
                    }
                    HStack{
                        TextField(s.tr("新字段","New field"),text:$name).padField().onSubmit{append()}
                        Menu{
                            ForEach(0..<6,id:\.self){i in Button(FieldSpec.names(s.en)[i]){type=i}}
                        }label:{Text(FieldSpec.names(s.en)[type])}.menuStyle(.borderlessButton).fixedSize()
                        IconKey("plus",s.tr("添加字段","Add field"),16){append()}
                    }
                    if type==5{TextField(s.tr("逗号分隔","Comma separated"),text:$options).padField()}
                    PaperRow(s.tr("显示","View")){
                        ToolModes(titles:s.en ? ["List","Calendar","Table"]:["列表","日历","对比表"],choice:$w.style)
                    }.padding(.top,12)
                    let dates=w.fields.filter{$0.type==4}
                    if !dates.isEmpty{
                        Picker(s.tr("日历依据","Calendar date"),selection:$w.dateField){
                            Text(s.tr("日期","Date")).tag(nil as UUID?)
                            ForEach(dates){f in Text(f.name).tag(Optional(f.id))}
                        }
                    }
                    Toggle(s.tr("当天提醒我","Check in on the day"),isOn:$w.follows).toggleStyle(PaperToggle())
                }.padding(.vertical,5)
            }
            HStack{Spacer();PaperCheck(ready:!w.name.clean.isEmpty){save()}}
        }
    }
}
extension FieldSpec{
    var choices:[String]{options.components(separatedBy:CharacterSet(charactersIn:",，")).map{$0.clean}.filter{!$0.isEmpty}}
    func valid(_ v:String)->Bool{
        if v.clean.isEmpty{return true}
        switch type{
        case 1:return Double(v.clean)?.isFinite==true
        case 3:return WebClip.parse(v.clean)?.url.absoluteString==v.clean
        case 5:return choices.contains(v.clean)
        default:return true
        }
    }
}
struct CustomEditor:View{
    @EnvironmentObject var s:Store
    let tool:ProjectTool
    let original:Item?
    @State var entry:Item
    @State var scheduled:Bool
    @State var remove=false
    init(tool:ProjectTool,entry:Item?,seed:String){
        self.tool=tool;original=entry
        _entry=State(initialValue:entry ?? Item(kind:.note,text:seed,mine:true,track:tool.track,restricted:true,workspace:tool.id,answers:[:]))
        _scheduled=State(initialValue:entry?.unscheduled != true)
    }
    func answer(_ f:FieldSpec)->Binding<String>{
        Binding(get:{entry.answers?[f.id] ?? ""},set:{v in var a=entry.answers ?? [:];a[f.id]=v;entry.answers=a})
    }
    @ViewBuilder func field(_ f:FieldSpec)->some View{
        let v=answer(f)
        switch f.type{
        case 4:
            HStack{
                DatePicker(f.name,selection:Binding(get:{parseYMD(v.wrappedValue) ?? s.now},set:{v.wrappedValue=ymd($0)}),displayedComponents:.date).labelsHidden().datePickerStyle(.compact)
                Spacer()
                IconKey(v.wrappedValue.isEmpty ? "plus":"xmark",v.wrappedValue.isEmpty ? s.tr("用今天","Use today"):s.tr("清除","Clear"),14){v.wrappedValue=v.wrappedValue.isEmpty ? ymd(s.now):""}
            }
            if v.wrappedValue.isEmpty {Text(s.tr("未设置","Unset")).font(.caption)}
        case 5:
            Picker(f.name,selection:v){Text("—").tag("");ForEach(Array(Set(f.choices)).sorted(),id:\.self){opt in Text(opt).tag(opt)}}.labelsHidden()
        default:
            HStack{
                TextField("—",text:v,axis:.vertical).padField().accessibilityLabel(f.name)
                if f.type==2{Menu{ForEach(s.names,id:\.self){name in Button(name){v.wrappedValue=name}}}label:{Glyph("person.2",15)}.menuStyle(.borderlessButton).frame(width:44)}
                if f.type==3,let u=WebClip.parse(v.wrappedValue)?.url{Link(destination:u){Glyph("arrow.up.right",16)}}
            }
        }
    }
    func save(){
        for f in tool.fields where !f.valid(entry.answers?[f.id] ?? ""){
            s.error=s.tr("请检查","Check")+" "+f.name;return
        }
        entry.text=entry.text.clean;entry.unscheduled = !scheduled
        entry.person=tool.fields.filter{$0.type==2}.compactMap{entry.answers?[$0.id]}.first ?? ""
        if original?.text != entry.text {entry.english=nil}
        s.saveRecord(entry);guard s.error==nil else{return};s.back();s.didCommit(entry,isNew:original==nil)
    }
    var body:some View{
        VStack{
            ScrollView{
                VStack(alignment:.leading,spacing:10){
                    PaperTitle(hint:s.tr("名称","Title"),text:$entry.text)
                    PaperRow(s.tr("日期","Date")){
                        if scheduled {PaperDate(date:$entry.date);Spacer()}
                        IconKey(scheduled ? "xmark":"plus",s.tr("日期","Date"),14){scheduled.toggle()}
                    }
                    ForEach(tool.fields){f in PaperRow(f.name){field(f)}}
                    if let m=s.item(entry.link) {Line5(icon:"link",text:m.display(s.en)){s.push(.screen(.related(m.id)))}}
                }.padding(.vertical,8)
            }
            HStack{
                if original != nil{IconKey("trash",s.tr("删除","Delete"),15){remove=true}}
                Spacer();PaperCheck(ready:!entry.text.clean.isEmpty){save()}
            }
        }.confirmationDialog(s.tr("删除这条记录？","Delete this entry?"),isPresented:$remove,titleVisibility:.visible){
            Button(s.tr("删除","Delete"),role:.destructive){s.removeRecord(entry);s.back()}
        }
    }
}


struct ProjectPage:View{
    @EnvironmentObject var s:Store
    let tool:ProjectTool
    @State var search=""
    @State var layout:Int?
    @State var sortIndex=1
    @State var ascending=false
    var rows:[Item]{
        let all=s.rowsFor(tool.id).filter{search.clean.isEmpty || $0.searchKey.localizedCaseInsensitiveContains(search)}
        return all.sorted{a,b in
            let values:(Item)->String={m in
                if sortIndex==0{return m.text}
                if sortIndex<2 || !tool.fields.indices.contains(sortIndex-2){return ymd(m.date)}
                return m.answers?[tool.fields[sortIndex-2].id] ?? ""
            }
            let v=values(a),w=values(b)
            if let x=Double(v),let y=Double(w){return ascending ? x<y:x>y}
            return v.localizedStandardCompare(w)==(ascending ? ComparisonResult.orderedAscending:.orderedDescending)
        }
    }
    var body:some View{
        let list=rows
        let view=layout ?? tool.style
        VStack(spacing:9){
            ToolStrip(titles:s.en ? ["List","Calendar","Table"]:["列表","日历","对比表"],choice:Binding(get:{view},set:{layout=$0}),find:$search){
                Menu{
                    Button(s.tr("编辑工具","Edit tool")){s.push(.screen(.builder(tool.id,[])))}
                    Button("Atlas"){s.openAtlas(tool.query(calendar:view==1))}
                    Button(s.tr("另存空模板","Duplicate empty")){var copy=tool;copy.id=UUID();copy.name+=" "+String(s.studio.tools.count+1);copy.alias="";copy.paused=true;s.putTool(copy);s.push(.screen(.builder(copy.id,[])))}
                    Button(tool.paused ? s.tr("恢复工具","Resume"):s.tr("收起工具","Pause")){var draft=tool;draft.paused.toggle();s.putTool(draft)}
                }label:{Glyph("ellipsis.circle",18)}.menuStyle(.borderlessButton).frame(width:42)
                IconKey("plus",s.tr("新增","Add"),16){s.push(.screen(.customEntry(tool.id,nil,"")))}
            }
            if view==1{
                MonthView(rows:list,query:tool.query(calendar:true)){date in
                    var q=tool.query();q.period = -1;q.since=date;q.until=date;s.openAtlas(q,at:date)
                }
            }else if view==2{
                let labels=(s.en ? ["Title","Date"]:["名称","日期"])+tool.fields.map(\.name)
                let columns=list.map{m in RecordColumn(id:m.id.uuidString,values:[m.text,m.unscheduled==true ? "—":ymd(m.date)]+tool.fields.map{m.answers?[$0.id] ?? ""})}
                RotatedTable(fields:labels,data:columns,textIndex:0,sortIndex:sortIndex,ascending:ascending,en:s.en,onSort:{i in if i==sortIndex {ascending.toggle()}else{sortIndex=i;ascending=true}},onOpen:{i in if list.indices.contains(i){s.editRecord(list[i])}})
            }else{
                ScrollView{
                    if list.isEmpty{EmptyMark()}
                    LazyVStack(spacing:0){ForEach(list){m in CabinetRow(m:m)}}
                }
            }
        }
    }
}

