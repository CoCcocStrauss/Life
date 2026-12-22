import SwiftUI
struct DoorGrid:View {
    @EnvironmentObject var s:Store
    var items:[Desk]
    var body:some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:0),count:min(4,max(1,items.count))),spacing:9) {
            ForEach(items){t in
                Button{s.openTool(t)} label:{
                    ToolFace(t.symbol,t.title(s.en))
                }.contextMenu{
                    if !t.virtual && t.id != "saved" {
                        Button(s.tr("新增","New")){s.openTool(t,create:true)}
                    }
                    if s.serviceGroups.contains(where:{$0.room==t.room && $0.available.contains(t.id)}) {
                        Button(s.tr("快捷方式","Shortcuts")){s.push(.layout(t.room))}
                    }
                }
            }
        }
    }
}
struct CabinetRow:View{
    @EnvironmentObject var s:Store
    let m:Item
    var body:some View{
        Button{
            if m.file?.desk=="profile" {s.push(.person(m.person))}
            else if m.kind == .clips {s.push(.viewer(m.id))}
            else {s.editRecord(m)}
        } label:{
            HStack(spacing:10){
                if let path=m.file?.photo {Thumbnail(path:path).frame(width:43,height:43).clipShape(RoundedRectangle(cornerRadius:7))}
                else {Glyph(m.desk?.symbol ?? m.kind.icon,16).frame(width:21)}
                VStack(alignment:.leading,spacing:4){
                    Text(m.display(s.en)).font(.system(size:13.5,weight:.medium)).lineLimit(2).multilineTextAlignment(.leading)
                    let hint=subtitle
                    if !hint.isEmpty {Text(hint).font(.system(size:11.5)).foregroundStyle(Color.sub).lineLimit(1)}
                }
                Spacer()
                if let c=m.cents {Text("¥"+money(c)).monospacedDigit().font(.system(size:12.5))}
                else if m.kind == .wish {Text(m.stateLabel(s.en)).font(.system(size:11))}
                else if m.done {Glyph("checkmark",13)}
                else {Text(shortDate(m.planned ?? m.date,s.en)).font(.system(size:11.5)).foregroundStyle(Color.sub)}
            }.frame(minHeight:68)
        }
        .modifier(Portable(item:m))
    }
    var subtitle:String{
        if let id=m.workspace,let w=s.toolByID(id){return w.fields.compactMap{m.answers?[$0.id]}.filter{!$0.isEmpty}.joined(separator:"   ")}
        if m.kind == .expense,let paid=m.paid,let mine=m.cents,paid>mine{return m.person+"  "+(m.settled==true ? s.tr("已结清","Repaid"):s.tr("待收 ","Due ")+money(m.stillDue))}
        if let due=m.due{return shortDate(due,s.en)}
        if let f=m.file,f.desk.isMedia{
            let marker=f.desk=="reading" && !f.marker.isEmpty ? (s.en ? "Page "+f.marker:"第 "+f.marker+" 页"):f.marker
            return [marker,m.person,f.note].filter{!$0.isEmpty}.joined(separator:"  ")}
        if m.kind == .gift {return m.incomingGift ? s.tr("来自 ","From ")+m.person:s.tr("送给 ","For ")+m.person}
        if let state=m.visitState {return state.label(s.en)+"  "+(m.pendingTopic.isEmpty ? m.person:m.pendingTopic)}
        if m.kind == .measure{return (m.measure ?? "")+" "+(m.unit ?? "")}
        if let f=m.file {
            if f.desk=="closet",let n=f.wears?.count,n>0 {return "\(n)"+s.tr(" 次穿着",n == 1 ? " wear":" wears")}
            if !f.note.isEmpty{return f.note}
            if !f.tag.isEmpty{return f.tag}
            if !f.place.isEmpty{return f.place}
        }
        return m.text==m.person ? "":m.person
    }
}
struct Cabinet:View {
    @EnvironmentObject var s:Store
    let room:Kind
    var tool:Desk?
    @State var find=""
    @State var month=Date()
    var rows:[Item]{
        var list=s.records(room)
        if let tool {
            list=list.filter{tool.matches($0)}
        }
        if room == .finance && tool==nil {
            list=list.filter{Calendar.current.isDate($0.date,equalTo:month,toGranularity:.month)}
        }
        return list.filter{find.isEmpty || $0.searchKey.localizedCaseInsensitiveContains(find)}
    }
    var body:some View{
        let list=rows
        VStack(spacing:8){
            ToolStrip(titles:[],choice:.constant(0),find:$find){
                if let tool,!tool.virtual{
                    IconKey("plus",s.tr("新增","Add"),16){s.openTool(tool,create:true)}
                } else if tool==nil && s.serviceGroups.contains(where:{$0.room==room}) {
                    IconKey("slider.horizontal.3",s.tr("编辑","Edit"),16){s.push(.layout(room))}
                }
            }
            ScrollView {
                LazyVStack(alignment:.leading,spacing:0){
                    if tool==nil {
                        if room == .care{Line5(icon:"target",text:s.tr("健康管理","Health plans")){s.push(.screen(.health))}}
                        DoorGrid(items:s.tools(room).filter{Family.root($0.id)==nil || Family.root($0.id)==$0.id}+(room == .finance ? [Desk.named("balances")]:[])).padding(.vertical,10)
                        overview(list).padding(.vertical,12)
                    }
                    if list.isEmpty && tool != nil {EmptyMark()}
                    if ["closet","outfit","video","board"].contains(tool?.id ?? "") {
                        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:14){
                            ForEach(list){m in
                                Button{if room == .clips{s.push(.viewer(m.id))}else{s.editRecord(m)}} label:{
                                    VStack(alignment:.leading,spacing:7){
                                        Poster(m:m).frame(height:150)
                                        Text(m.display(s.en)).font(.system(size:12.5)).lineLimit(1)
                                    }
                                }
                            }
                        }.padding(.top,8)
                    }else{
                        ForEach(list){m in CabinetRow(m:m)}
                    }
                }
            }.frame(maxHeight:.infinity)
        }
    }
    @ViewBuilder func overview(_ list:[Item])->some View {
        if room == .finance {
            let out=list.filter{$0.kind == .expense}.compactMap(\.cents).reduce(0,+)
            let income=list.filter{$0.file?.desk=="income"}.compactMap(\.cents).reduce(0,+)
            HStack{
                IconKey("chevron.left",s.tr("上个月","Earlier"),12){advance(-1)}
                Spacer();Text(month.formatted(.dateTime.year().month().locale(Locale(identifier:s.en ? "en_US":"zh_CN"))));Spacer()
                IconKey("chevron.right",s.tr("下个月","Later"),12){advance(1)}
            }
            HStack {Text(s.tr("支出","Spent")+"  ¥"+money(out));Spacer();Text(s.tr("收入","Income")+"  ¥"+money(income))}.font(.system(size:13,weight:.medium)).padding(.bottom,10)
        } else if room == .people {
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:9){
                    ForEach(s.names,id:\.self){name in
                        Button(name){s.push(.person(name))}.padding(.horizontal,7).frame(height:40)
                    }
                }
            }.padding(.vertical,10)
        } else {
            let items=s.tools(room).filter{!$0.virtual && $0.id != "saved"}
            ScrollView(.horizontal,showsIndicators:false){
                HStack(spacing:16){
                    ForEach(items){d in
                        let count=list.filter{d.matches($0)}.count
                        if count>0 {Button(d.title(s.en)+"  \(count)"){s.openTool(d)}}
                    }
                }.font(.system(size:12,weight:.medium))
            }.padding(.vertical,9)
        }
    }
    func advance(_ n:Int){month=Calendar.current.date(byAdding:.month,value:n,to:month) ?? month}
}
struct ToolList:View {
    @EnvironmentObject var s:Store
    let kind:Kind
    @State var query=""
    @State var month=Date()
    @State var stage:Int?
    var items:[Item] {
        let list=s.book.entries.reversed().filter { m in
            guard m.kind==kind else{return false}
            if kind == .expense && !Calendar.current.isDate(m.date,equalTo:month,toGranularity:.month) {return false}
            if kind == .application,let stage,m.stage != stage {return false}
            return query.isEmpty || (m.display(s.en)+" "+m.person).localizedCaseInsensitiveContains(query)
        }
        if kind == .birthday {return list.sorted{$0.birthday(s.now)<$1.birthday(s.now)}}
        if kind == .meet {return list.sorted{a,b in a.done != b.done ? !a.done:a.person<b.person}}
        return list.sorted{$0.date>$1.date}
    }
    var body:some View {
        let list=items
        VStack(spacing:8) {
            ToolStrip(titles:[],choice:.constant(0),find:$query){
                IconKey("plus",s.tr("新增","Add")){s.push(.write(kind,nil))}
            }
            if kind == .application {
                ScrollView(.horizontal,showsIndicators:false){
                    HStack(spacing:14){
                        ForEach(0..<5,id:\.self){i in
                            let count=s.book.entries.filter{$0.kind == .application && $0.stage==i}.count
                            Button {
                                stage=stage == i ? nil:i
                            } label:{
                                Text(Item(kind:.application,text:"",stage:i).stageName(s.en)+"  "+String(count))
                                    .font(.system(size:12,weight:stage==i ? .bold:.regular))
                                    .frame(height:31).underline(stage==i)
                            }
                        }
                    }
                }
            }
            if kind == .expense {
                HStack {
                    IconKey("chevron.left",s.tr("上月","Earlier"),12){month=Calendar.current.date(byAdding:.month,value:-1,to:month) ?? month}
                    Text(month.formatted(.dateTime.year().month().locale(Locale(identifier:s.en ? "en_US":"zh_CN"))))
                    Spacer()
                    Text("¥"+money(list.compactMap(\.cents).reduce(0,+))).monospacedDigit()
                    IconKey("chevron.right",s.tr("下月","Later"),12){month=Calendar.current.date(byAdding:.month,value:1,to:month) ?? month}
                }.font(.system(size:13,weight:.medium))
            }
            ScrollView {
                LazyVStack(spacing:0) {
                    if list.isEmpty {EmptyMark()}
                    ForEach(list){ m in
                        HStack(spacing:10){
                            if kind == .meet {
                                IconKey(m.done ? "checkmark.circle.fill":"circle",s.tr("聊过","Discussed"),16){s.toggle(m.id)}
                            }
                            Button {s.push(.task(m.id))} label:{
                                HStack {
                                    Text(m.display(s.en)).strikethrough(m.done).lineLimit(2).multilineTextAlignment(.leading)
                                    Spacer()
                                    if kind == .birthday {
                                        let d=m.birthday(s.now)
                                        let n=Calendar.current.dateComponents([.day],from:dayStart(s.now),to:dayStart(d)).day ?? 0
                                        Text(shortDate(d,s.en)).font(.system(size:12)).foregroundStyle(Color.sub)
                                        Text(n==0 ? s.tr("今天","Today"):"\(n)"+s.tr(" 天","d")).monospacedDigit()
                                    } else if kind == .application {Text(m.stageName(s.en)).font(.system(size:12)).foregroundStyle(Color.sub)}
                                    else if kind == .measure {Text((m.measure ?? "")+" "+(m.unit ?? "")).monospacedDigit();Text(shortDate(m.date,s.en)).font(.system(size:11.5)).foregroundStyle(Color.sub)}
                                    else if let c=m.cents {Text("¥"+money(c)).monospacedDigit()}
                                    else {Text(m.person).lineLimit(2).foregroundStyle(Color.sub)}
                                }.frame(minHeight:61)
                            }
                        }
                    }
                }
            }.frame(maxHeight:.infinity)
        }
    }
}
struct ShortList:View {
    @EnvironmentObject var s:Store
    var body:some View {
        let pool=s.tasks.filter{!$0.done && s.active($0.track) && ($0.effort ?? 999)<=10 && ($0.day==nil || sameDay($0.day!,s.now))}
        ScrollView {
            VStack(spacing:2) {
                if pool.isEmpty {EmptyMark()}
                ForEach(pool){m in
                    HStack{
                        TaskRow(item:m,more:true)
                        IconKey("play.fill",s.tr("开始","Start"),14){
                            s.update(m.id){$0.planned=s.now;$0.unscheduled=false}
                            s.selected=m.id;s.tab=0;s.panel=nil;s.start(minutes:m.effort ?? 10)
                        }.disabled(s.book.session != nil)
                    }
                    Divider()
                }
            }
        }.frame(height:min(320,max(100,CGFloat(pool.count)*58)))
    }
}
