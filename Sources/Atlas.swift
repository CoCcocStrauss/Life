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
struct MonthGrid<Mark:View>:View {
    @EnvironmentObject var s:Store
    let date:Date
    var minimum:Date?=nil
    var showsSelection=true
    var detail:(Date)->String={_ in ""}
    var select:(Date)->Void
    @ViewBuilder var mark:(Date)->Mark
    var body:some View {
        let cal=Calendar.current
        let start=cal.dateInterval(of:.month,for:date)?.start ?? dayStart(date)
        let offset=(cal.component(.weekday,from:start)+5)%7
        let count=cal.range(of:.day,in:.month,for:start)?.count ?? 30
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:0),count:7),spacing:2){
            ForEach(0..<7,id:\.self){i in
                Text((s.en ? ["M","T","W","T","F","S","S"]:["一","二","三","四","五","六","日"])[i]).font(.system(size:11)).foregroundStyle(Color.sub).frame(height:26)
            }
            ForEach(0..<(count+offset),id:\.self){i in
                if i<offset {Color.clear.frame(height:40)}
                else {
                    let day=shiftDay(start,i-offset)
                    let selected=showsSelection && sameDay(day,date)
                    let enabled=day >= (minimum ?? .distantPast)
                    Button{select(day)}label:{
                        VStack(spacing:3){
                            Text(String(i-offset+1)).font(.system(size:13)).monospacedDigit()
                                .frame(width:29,height:29).foregroundStyle(selected ? Color.white:Color.ink)
                                .background(selected ? Color.ink:Color.clear,in:Circle())
                                .overlay(Circle().stroke(sameDay(s.now,day) ? Color.ink:Color.clear,lineWidth:0.8))
                            mark(day).frame(height:4)
                        }.frame(maxWidth:.infinity,minHeight:40).contentShape(Rectangle())
                    }.disabled(!enabled).opacity(enabled ? 1:0.25).accessibilityLabel(shortDate(day,s.en)).accessibilityValue(detail(day))
                        .accessibilityAddTraits(selected ? .isSelected:[])
                }
            }
        }
    }
}
struct MonthView:View{
    @EnvironmentObject var s:Store
    var rows:[Item]
    var query:Extraction?=nil
    var onTable:((Date)->Void)?=nil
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
        MonthGrid(date:day,showsSelection:!undated,detail:{String(mapped[$0]?.count ?? 0)},select:{s.focusDate=$0;undated=false}){date in
            HStack(spacing:2){
                ForEach((mapped[date] ?? []).prefix(3)){m in
                    Circle().strokeBorder(Color.ink,lineWidth:1).background(m.anticipated ? Color.clear:Color.ink,in:Circle()).frame(width:4,height:4)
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
                    if let onTable,!undated {IconKey("tablecells",s.tr("当天表格","Day table"),16){onTable(day)}}
                }.font(.system(size:12.5)).frame(minHeight:40)
                if list.isEmpty {EmptyMark()}
                ForEach(list){m in CabinetRow(m:m)}
            }
        }
        .simultaneousGesture(MagnifyGesture().onEnded{v in if v.magnification<0.8{yearView=true}else if v.magnification>1.2{yearView=false}})
    }
}
struct AtlasScope: Codable,Equatable {
    var word=""
    var person=""
    var track:UUID?
    var empty:Bool {word.clean.isEmpty && person.isEmpty && track==nil}
    func matches(_ m:Item)->Bool {
        if let track,track != m.track {return false}
        if !person.isEmpty {
            let key=person.folded
            let linked=(m.kind != .location && m.hasPerson(key)) || m.file?.peer.folded==key ||
                (m.kind == .birthday && m.text.folded==key)
            if !linked {return false}
        }
        return word.clean.isEmpty || m.searchKey.localizedCaseInsensitiveContains(word.clean)
    }
    @MainActor func title(_ s:Store)->String {
        [person,s.track(track)?.title(s.en) ?? "",word.clean].filter{!$0.isEmpty}.joined(separator:"   ")
    }
}
extension Store {
    var atlasPeople:[String] {
        var names=Set(self.names)
        for m in book.entries where m.kind != .location && !m.person.clean.isEmpty {names.insert(m.person)}
        return names.sorted{$0.localizedStandardCompare($1) == .orderedAscending}
    }
    var calendarRows:[Item] {
        let kind=atlasKind
        return book.entries.filter{m in
            guard m.kind != .chat,m.special==nil,m.replyTo==nil,atlasScope.matches(m) else{return false}
            if !studio.privateAtlas && kind.isEmpty && !allowsSources(m,{ !$0.confidential }) {
                // An explicit person selection includes their address-book history.
                guard !atlasScope.person.isEmpty, [.people,.gift,.meet,.birthday].contains(m.kind),
                      !m.hidden,m.privateNote != true,m.restricted != true else {return false}
            }
            if kind=="media"{return m.file?.desk.isMedia==true}
            if kind=="visit"{return m.visitState != nil}
            if let id=UUID(uuidString:kind){return m.workspace==id}
            if let k=Kind(rawValue:kind){return m.kind==k || m.desk?.room==k}
            return true
        }.sorted{$0.date>$1.date}
    }
    func scoped(_ original:Extraction)->Extraction {
        guard !atlasScope.empty else {return original}
        var q=original
        if !(q.scopes ?? []).contains(atlasScope) {q.scopes=(q.scopes ?? [])+[atlasScope]}
        q.id=UUID()
        return q
    }
}
struct AtlasHome:View {
    @EnvironmentObject var s:Store
    @Environment(\.accessibilityReduceMotion) var reduce
    var motion:Animation? {reduce ? nil:.easeOut(duration:0.17)}
    func reveal(_ open:Bool){withAnimation(motion){s.atlasFilterOpen=open}}
    func chip(_ name:String,_ selected:Bool,_ choose:@escaping ()->Void)->some View {
        Button(action:choose){
            Text(name).lineLimit(1).font(.system(size:12)).padding(.horizontal,11).frame(height:30)
                .foregroundStyle(selected ? Color.white:Color.ink).background(selected ? Color.ink:Color.fog,in:Capsule())
        }.accessibilityAddTraits(selected ? .isSelected:[])
    }
    func pick(_ key:String,_ text:String)->some View {
        chip(text,s.atlasKind==key){s.atlasKind = s.atlasKind==key ? "":key}
    }
    var filters:some View {
        VStack(spacing:9){
            HStack(spacing:5){
                SearchLine(find:$s.atlasScope.word)
                if !s.atlasScope.empty {IconKey("arrow.counterclockwise",s.tr("清除","Clear"),15){s.atlasScope=AtlasScope()}}
                IconKey("checkmark",s.tr("收起","Done"),16){reveal(false)}
            }.padding(.horizontal,16)
            if !s.atlasPeople.isEmpty{
                facets("person") {
                    ForEach(s.atlasPeople,id:\.self){p in
                        chip(p,s.atlasScope.person==p){s.atlasScope.person=s.atlasScope.person==p ? "":p}
                    }
                }
            }
            if !s.tracks.isEmpty {
                facets("flag"){
                    ForEach(s.tracks){t in
                        chip(t.title(s.en),s.atlasScope.track==t.id){s.atlasScope.track=s.atlasScope.track==t.id ? nil:t.id}
                    }
                }
            }
        }.padding(.bottom,6)
    }
    func facets<C:View>(_ symbol:String,@ViewBuilder content:()->C)->some View{
        HStack(spacing:10){
            Glyph(symbol,14).frame(width:20)
            ScrollView(.horizontal,showsIndicators:false){HStack(spacing:6){content()}.padding(.trailing,16)}
        }.padding(.leading,18).fixedSize(horizontal:false,vertical:true)
    }
    var body:some View{
        VStack(spacing:7){
            ChoiceBar(options:s.en ? ["Calendar","Queries"]:["日历","取数"],index:$s.atlasMode,equalWidth:true,again:{reveal(!s.atlasFilterOpen)})
                .contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance:12).onEnded{v in
                    let dy=v.translation.height
                    if abs(dy)>21 && abs(dy)>abs(v.translation.width){reveal(dy>0)}
                })
                .accessibilityAction(named:Text(s.tr("筛选","Filters"))){reveal(!s.atlasFilterOpen)}
            if s.atlasFilterOpen {filters.transition(.opacity.combined(with:.move(edge:.top)))}
            else if !s.atlasScope.empty {
                HStack{
                    Button{reveal(true)}label:{Text(s.atlasScope.title(s)).lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)}
                    IconKey("xmark",s.tr("清除","Clear"),13){s.atlasScope=AtlasScope()}
                }.font(.system(size:13,weight:.medium)).padding(.horizontal,20)
            }
            if s.atlasMode==1 {ArchivePage()}
            else {
                ScrollView(.horizontal,showsIndicators:false){
                    HStack(spacing:6){
                        pick("",s.tr("全部","All"))
                        ForEach([Kind.task,.expense,.people,.care,.measure,.mood,.finance,.clips,.wish,.birthday,.gift,.application,.journal,.things,.places,.boundary],id:\.self){k in pick(k.rawValue,k.serviceTitle(s.en))}
                        pick("visit",s.tr("约见","Meetups"));pick("media",s.tr("书影音","Media"))
                        ForEach(s.studio.tools){w in pick(w.id.uuidString,w.name)}
                    }.padding(.horizontal,16)
                }.fixedSize(horizontal:false,vertical:true)
                MonthView(rows:s.calendarRows).padding(.horizontal,18)
            }
        }
    }
}
