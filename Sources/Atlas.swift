import SwiftUI

func ymd(_ d:Date)->String{
    let c=Calendar(identifier:.gregorian).dateComponents([.year,.month,.day],from:d)
    return String(format:"%04d-%02d-%02d",c.year ?? 0,c.month ?? 0,c.day ?? 0)
}
func parseYMD(_ v:String?)->Date?{
    guard let v else{return nil}
    let a=v.split(separator:"-").compactMap{Int($0)}
    guard a.count==3,let d=Calendar(identifier:.gregorian).date(from:DateComponents(year:a[0],month:a[1],day:a[2])),ymd(d)==v else{return nil}
    return d
}
extension ProjectTool{
    func stamp(_ m:Item)->Date?{
        if let f=dateField{return parseYMD(m.answers?[f])}
        return m.unscheduled==true ? nil:m.date
    }
    func query(calendar:Bool=false)->Extraction{
        var q=Extraction(.note)
        q.project=id;q.name=name;q.customFields=fields;q.projectDay=dateField;q.calendar=calendar;q.projection=[.name,.date]
        return q
    }
}
extension Item{
    func atlasDay(_ year:Int)->Date?{
        if kind == .task{return day}
        if visitState == .idea || unscheduled==true{return nil}
        if kind == .birthday{
            var c=Calendar.current.dateComponents([.month,.day],from:planned ?? date)
            c.year=year;return Calendar.current.date(from:c)
        }
        return due ?? date
    }
    var anticipated:Bool{kind == .birthday || (kind == .task && !done) || visitState == .date || due != nil || date>Date()}
}
extension Extraction{
    func stamp(_ m:Item,year:Int)->Date?{
        if dateField == .completed{return m.finished}
        if dateField == .planned{return m.day}
        if dateField == .date{return m.date}
        if let field=projectDay{return parseYMD(m.answers?[field])}
        return m.atlasDay(year)
    }
}
struct MonthView:View{
    @EnvironmentObject var s:Store
    var rows:[Item]
    var query:Extraction?=nil
    var onTable:(Date)->Void
    @State var yearView=false
    @State var undated=false
    @State var folded=false
    let cal=Calendar.current
    var day:Date{s.focusDate}
    var start:Date{cal.dateInterval(of:.month,for:day)?.start ?? day}
    var year:Int{cal.component(.year,from:day)}
    var locale:Locale{Locale(identifier:s.en ? "en_US":"zh_CN")}
    func groups()->[Date:[Item]]{
        var dict=[Date:[Item]]()
        for m in rows {
            let d:Date?
            if let query {d=query.stamp(m,year:year)}
            else if let id=m.workspace,let w=s.toolByID(id){d=w.stamp(m)}
            else{d=m.atlasDay(year)}
            dict[d.map(dayStart) ?? Date.distantPast,default:[]].append(m)
        }
        return dict
    }
    func move(_ n:Int){
        undated=false
        s.focusDate=cal.date(byAdding:yearView ? .year:.month,value:n,to:day) ?? day
    }
    var bar:some View{
        HStack(spacing:0){
            Button{yearView.toggle()}label:{HStack{
                Text(yearView ? String(year):day.formatted(.dateTime.year().month(.wide).locale(locale))).font(.system(size:16,weight:.semibold))
                Glyph("chevron.down",10)
            }}
            Spacer()
            Button(s.tr("今天","Today")){s.focusDate=dayStart(s.now);undated=false;yearView=false;folded=false}.font(.system(size:12)).padding(.horizontal,11).frame(height:31).background(Color.fog,in:Capsule())
            IconKey("chevron.left",s.tr("上一页","Earlier"),14){move(-1)}
            IconKey("chevron.right",s.tr("下一页","Next"),14){move(1)}
        }
    }
    func monthly(_ mapped:[Date:[Item]])->some View{
        let offset=(cal.component(.weekday,from:start)+5)%7
        let count=cal.range(of:.day,in:.month,for:start)?.count ?? 30
        return LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:0),count:7),spacing:2){
            ForEach(0..<7,id:\.self){i in
                Text((s.en ? ["M","T","W","T","F","S","S"]:["一","二","三","四","五","六","日"])[i]).font(.system(size:11)).foregroundStyle(Color.sub).frame(height:26)
            }
            ForEach(0..<(count+offset),id:\.self){i in
                if i<offset{Color.clear.frame(height:40)}
                else{
                    let date=shiftDay(start,i-offset)
                    let selected=sameDay(date,day) && !undated
                    let ms=mapped[date] ?? []
                    Button{s.focusDate=date;undated=false}label:{
                        VStack(spacing:3){
                            Text(String(i-offset+1)).font(.system(size:13)).monospacedDigit()
                            .frame(width:29,height:29).foregroundStyle(selected ? Color.white:Color.ink)
                            .background(selected ? Color.ink:Color.clear,in:Circle())
                            .overlay(Circle().stroke(sameDay(s.now,date) ? Color.ink:Color.clear,lineWidth:0.8))
                            HStack(spacing:2){
                                ForEach(ms.prefix(3)){m in
                                    Circle().strokeBorder(Color.ink,lineWidth:1).background(m.anticipated ? Color.clear:Color.ink,in:Circle()).frame(width:4,height:4)
                                }
                            }.frame(height:4)
                        }.frame(maxWidth:.infinity,minHeight:40).contentShape(Rectangle())
                    }.accessibilityLabel(shortDate(date,s.en)+"  "+String(ms.count))
                }
            }
        }
    }
    func annual(_ mapped:[Date:[Item]])->some View{
        let first=cal.dateInterval(of:.year,for:day)?.start ?? day
        return LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:18){
            ForEach(0..<12,id:\.self){i in
                let m=cal.date(byAdding:.month,value:i,to:first)!
                let days=cal.range(of:.day,in:.month,for:m)?.count ?? 30
                Button{s.focusDate=m;yearView=false;folded=false;undated=false}label:{
                    VStack(alignment:.leading){
                        Text(m.formatted(.dateTime.month().locale(locale))).font(.system(size:12,weight:.medium))
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:7),spacing:3){
                            ForEach(0..<days,id:\.self){d in
                                let count=mapped[shiftDay(m,d)]?.count ?? 0
                                RoundedRectangle(cornerRadius:2).fill(count==0 ? Color.fog:Color.ink.opacity(min(1,0.25+Double(count)*0.21))).frame(height:9)
                            }
                        }
                    }
                }
            }
        }.padding(.vertical,13)
    }
    var body:some View{
        let mapped=groups()
        let list=mapped[undated ? .distantPast:dayStart(day)] ?? []
        ScrollView{
            VStack(spacing:6){
                bar
                if yearView {annual(mapped)}
                else if !folded {monthly(mapped)}
                Divider()
                HStack(spacing:12){
                    Button{folded.toggle();yearView=false;undated=false}label:{
                        Text(shortDate(day,s.en)).fontWeight(.medium);Glyph(folded ? "chevron.down":"chevron.up",10)
                    }
                    Spacer()
                    if let absent=mapped[.distantPast]{Button(s.tr("未定日期 ","Undated ")+String(absent.count)){undated.toggle()}.fontWeight(undated ? .bold:.regular)}
                    if !undated {IconKey("tablecells",s.tr("当天表格","Day table"),16){onTable(day)}}
                }.font(.system(size:12.5)).frame(minHeight:40)
                if list.isEmpty {EmptyMark()}
                ForEach(list){m in CabinetRow(m:m)}
            }
        }
        .simultaneousGesture(MagnifyGesture().onEnded{v in if v.magnification<0.8{yearView=true}else if v.magnification>1.2{yearView=false}})
    }
}
struct AtlasHome:View{
    @EnvironmentObject var s:Store
    @State var filter=""
    @State var query=""
    @State var person=""
    @State var track:UUID?
    @State var singleDay=false
    @State var find=false
    var calendarRows:[Item]{
        s.book.entries.filter{m in
            guard m.kind != .chat,m.special==nil,m.replyTo==nil else{return false}
            if m.confidential && !s.studio.privateAtlas && filter.isEmpty{return false}
            if let track,track != m.track{return false}
            if !person.isEmpty && m.person != person{return false}
            if !query.isEmpty && !m.searchKey.localizedCaseInsensitiveContains(query){return false}
            if filter=="media"{return m.file?.desk.isMedia==true}
            if filter=="visit"{return m.visitState != nil}
            if !filter.isEmpty {
                if let id=UUID(uuidString:filter){return m.workspace==id}
                if let kind=Kind(rawValue:filter){return m.kind==kind || m.desk?.room==kind}
            }
            return true
        }.sorted{$0.date>$1.date}
    }
    var projects:[ProjectTool]{s.studio.tools}
    func pick(_ key:String,_ text:String)->some View{
        Button{filter=key}label:{Text(text).lineLimit(1).padding(.horizontal,12).frame(height:31).foregroundStyle(filter==key ? Color.white:Color.ink).background(filter==key ? Color.ink:Color.fog,in:Capsule())}
    }
    var body:some View{
        VStack(spacing:8){
            HStack{
                Picker("",selection:$s.atlasMode){
                    Text(s.tr("日历","Calendar")).tag(0);Text(s.tr("表格","Table")).tag(1);Text(s.tr("取数","Queries")).tag(2)
                }.pickerStyle(.segmented).labelsHidden()
                if s.atlasMode != 2{IconKey("line.3.horizontal.decrease",s.tr("筛选","Filter"),16){find.toggle()}}
            }.padding(.horizontal,16)
            if s.atlasMode == 2 {ArchivePage()}
            else {
                if find{
                    HStack{
                        SearchLine(find:$query)
                        Menu {
                            Button(s.tr("全部","All")){person=""}
                            ForEach(s.names,id:\.self){n in Button(n){person=n}}
                        }label:{Text(person.isEmpty ? s.tr("人物","Person"):person)}.menuStyle(.borderlessButton).frame(maxWidth:84)
                        Menu{
                            Button(s.tr("全部主线","All tracks")){track=nil}
                            ForEach(s.tracks){t in Button(t.title(s.en)){track=t.id}}
                        }label:{Text(s.track(track)?.title(s.en) ?? s.tr("主线","Track")).lineLimit(1)}.menuStyle(.borderlessButton).frame(maxWidth:84)
                    }.padding(.horizontal,15)
                }
                ScrollView(.horizontal,showsIndicators:false){
                    HStack(spacing:6){
                        pick("",s.tr("全部","All"))
                        ForEach([Kind.task,.expense,.care,.measure,.mood,.finance,.clips,.wish,.birthday,.gift,.application,.journal,.things,.places],id:\.self){k in pick(k.rawValue,k.serviceTitle(s.en))}
                        pick("visit",s.tr("约见","Meetups"));pick("media",s.tr("书影音","Media"))
                        ForEach(projects){w in pick(w.id.uuidString,w.name)}
                    }.font(.system(size:12)).padding(.horizontal,16)
                }.fixedSize(horizontal:false,vertical:true)
                let list=calendarRows
                if s.atlasMode==0{
                    MonthView(rows:list){_ in singleDay=true;s.atlasMode=1}.padding(.horizontal,18)
                }else{
                    HStack{
                        Text(shortDate(s.focusDate,s.en));Spacer()
                        Button(singleDay ? s.tr("查看整月","Full month"):s.tr("只看当天","Day only")){singleDay.toggle()}
                    }.font(.system(size:12)).padding(.horizontal,18).frame(height:34)
                    AtlasRows(list:list,day:s.focusDate,single:singleDay)
                }
            }
        }
    }
}
struct AtlasRows:View{
    @EnvironmentObject var s:Store
    let list:[Item]
    let day:Date
    var single:Bool
    @State private var sort=1
    @State private var ascending=false
    var body:some View{
        let year=Calendar.current.component(.year,from:day)
        let subset=list.filter{m in
            let d=m.workspace.flatMap{s.toolByID($0)}.map{$0.stamp(m)} ?? m.atlasDay(year)
            guard let d else{return false}
            return Calendar.current.isDate(d,equalTo:day,toGranularity:single ? .day:.month)
        }
        let headings=s.en ? ["Title","Date","Tool","Person","CNY","Notes"]:["内容","日期","工具","人物","金额","备注"]
        let records=subset.map{m -> RecordColumn in
            let w=m.workspace.flatMap{s.toolByID($0)}
            let d=w?.stamp(m) ?? m.atlasDay(year)
            let name=w?.name ?? m.desk?.title(s.en) ?? m.kind.title(s.en)
            let extra=w?.fields.compactMap{m.answers?[$0.id]}.joined(separator:"  ") ?? m.file?.note ?? ""
            return RecordColumn(id:m.id.uuidString,values:[m.display(s.en),d.map(ymd) ?? "",name,m.person,m.cents.map(money) ?? "",extra])
        }
        let sorted=records.sorted {a,b in
            let lhs=a.values[sort],rhs=b.values[sort]
            if lhs.isEmpty || rhs.isEmpty {return !lhs.isEmpty && rhs.isEmpty}
            if sort==4,let x=Double(lhs),let y=Double(rhs){return ascending ? x<y:x>y}
            return lhs.localizedStandardCompare(rhs)==(ascending ? .orderedAscending:.orderedDescending)
        }
        RotatedTable(fields:headings,data:sorted,textIndex:0,sortIndex:sort,ascending:ascending,en:s.en,onSort:{i in
            ascending=sort==i ? !ascending:true;sort=i
        },onOpen:{i in
            if sorted.indices.contains(i),let id=UUID(uuidString:sorted[i].id),let row=s.item(id){s.editRecord(row)}
        })
    }
}

