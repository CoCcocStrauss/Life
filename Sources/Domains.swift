import SwiftUI

struct LibraryDoors:View{
    @EnvironmentObject var s:Store
    var body:some View{
        HStack(spacing:0){
            ForEach([Kind.clips,.wish,.places]){k in
                Button{s.push(.section(k))}label:{ToolFace(k.areaSymbol,k.serviceTitle(s.en))}
                .contextMenu{Button(s.tr("新增","New")){s.openTool(.named(k == .wish ? "buy":k == .clips ? "link":"go"),create:true)}}
            }
            Button{s.push(.screen(.family("media")))}label:{ToolFace("books.vertical",s.tr("豆花","Douhua"))}
        }
    }
}
struct LibraryPage:View{
    @EnvironmentObject var s:Store
    var body:some View{
        let list=s.book.entries.filter{[Kind.clips,.places,.wish].contains($0.kind) || $0.file?.desk.isMedia==true}.sorted{$0.date>$1.date}
        ScrollView{
            LibraryDoors().padding(.vertical)
            Line5(icon:"square.stack.3d.up",text:s.tr("整理收藏","Organize saves")){s.push(.screen(.snippets))}
            LazyVStack(spacing:0){ForEach(list){m in CabinetRow(m:m)}}
        }
    }
}
extension Item{
    var outstanding:Int {max(0,(paid ?? 0)-(moneyMove?.original ?? cents ?? 0))}
    var balance:Bool {kind == .expense && outstanding>0}
}
func validPrice(_ v:String)->Int?{
    guard v.clean.match(#"^\d{1,10}([.,]\d{1,2})?$"#) != nil,let a=Double(v.clean.replacingOccurrences(of:",",with:".")) else{return nil}
    return Int((a*100).rounded())
}
struct FamilyView:View{
    @EnvironmentObject var s:Store
    let id:String
    @State var selected=0
    @State var find=""
    @State var month=Date()
    @State var finished=false
    var keys:[String]{Family.sets[id] ?? [id]}
    var key:String{keys.indices.contains(selected) ? keys[selected]:keys[0]}
    var list:[Item]{
        let k=Desk.named(key)
        let all=s.book.entries.filter{m in
            let match=key=="balances" ? m.balance && (m.settled==true)==finished : k.matches(m) || (key=="medicine" && m.regimen?.isEmpty==false)
            if ["expense","income","budget"].contains(key) && !Calendar.current.isDate(m.date,equalTo:month,toGranularity:.month){return false}
            return match && (find.clean.isEmpty || m.searchKey.localizedCaseInsensitiveContains(find))
        }
        if key=="subscription"{return all.sorted{($0.due ?? .distantFuture)<($1.due ?? .distantFuture)}}
        return all.sorted{$0.date>$1.date}
    }
    func add(){
        if key=="balances"{s.push(.entry("expense",nil,nil))}
        else{s.openTool(.named(key),create:true)}
    }
    var body:some View{
        let entries=list
        VStack(spacing:8){
            ToolStrip(titles:keys.count>1 ? keys.map(segment):[],choice:$selected,find:$find){
                IconKey("plus",s.tr("新增","Add"),17){add()}
            }
            if ["expense","income","budget"].contains(key){
                HStack{
                    IconKey("chevron.left",s.tr("上月","Earlier"),13){move(-1)}
                    Spacer();Text(month.formatted(.dateTime.year().month().locale(Locale(identifier:s.en ? "en_US":"zh_CN"))));Spacer()
                    IconKey("chevron.right",s.tr("下月","Later"),13){move(1)}
                }
            }
            if key=="balances"{
                ToolModes(titles:[s.tr("待收","Open"),s.tr("已结清","Settled")],choice:Binding(get:{finished ? 1:0},set:{finished=$0==1}))
            }
            ScrollView{
                LazyVStack(alignment:.leading,spacing:0){
                    if id=="closet" {
                        Line5(icon:"bubble.left",text:s.tr("今天穿什么","What should I wear?"),value:"Master"){s.panel=nil;s.tab=0;s.editKind = .chat;s.composer=s.tr("今天穿什么","What should I wear today?");s.send()}
                    }
                    if ["expense","income","balances"].contains(key){
                        let total=entries.reduce(0){$0+(key=="balances" ? (finished ? $1.outstanding:$1.stillDue):($1.cents ?? 0))}
                        Text("¥ "+money(total)).font(.system(size:25,weight:.medium)).monospacedDigit().padding(.vertical,12)
                        if key=="expense"{
                            let paid=entries.compactMap{$0.paid ?? $0.cents}.reduce(0,+)
                            Text(s.tr("实际付款  ¥ ","Paid  ¥ ")+money(paid)).font(.caption).foregroundStyle(Color.sub).padding(.bottom,12)
                        }
                        Color.clear.frame(height:12)
                    }
                    if entries.isEmpty{EmptyMark()}
                    ForEach(entries){m in
                        if key=="budget",let limit=m.cents{
                            let used=s.book.entries.filter{$0.kind == .expense && ($0.file?.tag.folded==m.text.folded || m.text=="全部" || m.text.lowercased()=="all") && Calendar.current.isDate($0.date,equalTo:month,toGranularity:.month)}.compactMap(\.cents).reduce(0,+)
                            HStack{ProgressView(value:min(1,Double(used)/Double(max(limit,1))));Text("¥"+money(used)).font(.caption)}.padding(.top,10)
                        }
                        if key=="balances"{
                            HStack{
                                Button{s.editRecord(m)}label:{VStack(alignment:.leading,spacing:5){Text(m.person);Text(m.display(s.en)).foregroundStyle(Color.sub).font(.caption)};Spacer();Text("¥"+money(finished ? m.outstanding:m.stillDue))}
                                IconKey(finished ? "checkmark.circle.fill":"circle",s.tr("结清","Settle"),17){s.update(m.id){$0.settled = !finished}}
                            }.frame(minHeight:58)
                            Color.clear.frame(height:12)
                        }else{
                            CabinetRow(m:m)
                            if key=="medicine",let v=m.regimen{Text(v).font(.caption).padding(.vertical,7)}
                        }
                    }
                }
            }
        }.onAppear{selected=s.familySelection[id] ?? 0}
        .onChange(of:selected){_,choice in s.familySelection[id]=choice;find=""}
    }
    func segment(_ k:String)->String{
        if k=="symptom"{return s.tr("感受","Body")}
        if k=="expense"{return s.tr("支出","Expenses")}
        if k=="balances"{return s.tr("垫付","Shared")}
        return Desk.named(k).title(s.en)
    }
    func move(_ i:Int){month=Calendar.current.date(byAdding:.month,value:i,to:month) ?? month}
}


struct MoneyPlan:Codable,Equatable{
    var saving=false
    var target=0
    var enabled=true
    var remind=false
    var track:UUID?
}
struct MonthTotals {
    var income=0
    var spent=0
    var net:Int {income-spent}
    func progress(_ plan:MoneyPlan)->Int {plan.saving ? net:spent}
}
extension Store {
    func totals(at date:Date)->MonthTotals{
        var result=MonthTotals()
        for m in book.entries where m.date<=date && Calendar.current.isDate(m.date,equalTo:date,toGranularity:.month) {
            if m.kind == .expense {result.spent += m.cents ?? 0}
            if m.file?.desk=="income" {result.income += m.cents ?? 0}
        }
        return result
    }
    func moneyQuestion(_ q:String)->Bool{
        q.hasAny(["这个月存了多少","本月存了多少","这个月攒了多少","攒了多少钱","这个月花了多少","本月花了多少","这个月还能花多少","本月结余","省钱计划","攒钱进度","how much did i save this month","how much have i saved this month","how much have i spent this month","how much did i spend this month","monthly balance"])
    }
    func moneyReply(at date:Date) {
        let total=totals(at:date)
        var cn="按账本算，这个月收入 ¥\(money(total.income))，自己花了 ¥\(money(total.spent))，结余 ¥\(money(total.net))。"
        var en="So far this month you logged ¥\(money(total.income)) in income and ¥\(money(total.spent)) in personal spending. That leaves ¥\(money(total.net))."
        if let plan=studio.moneyPlan,plan.enabled,active(plan.track),plan.target>0 {
            let gap=plan.target-total.progress(plan)
            let amount="¥"+money(abs(gap))
            if plan.saving {
                cn+=gap>0 ? "\n离本月的小目标还差 \(amount)。":"\n这个月的攒钱目标已经达到了。"
                en+=gap>0 ? "\nYou’re \(amount) away from your savings goal.":"\nYou’ve hit your savings goal for this month."
            }else{
                cn+=gap>=0 ? "\n这个月还可以花 \(amount)。":"\n比原先定的上限多了 \(amount)。"
                en+=gap>=0 ? "\nYou have \(amount) left in your budget.":"\nThat’s \(amount) over your limit."
            }
        }
        respond(cn,en,Dialogue(topic:"moneyPlan"),buttons:["payments","moneyPlan"])
    }
    func checkMoney(at date:Date)->Bool{
        guard let plan=studio.moneyPlan,plan.enabled,plan.target>0,plan.remind,active(plan.track) else{return false}
        let sum=totals(at:date)
        let key:String
        if plan.saving {
            if sum.net>=plan.target {key="saved"}
            else if Calendar.current.component(.day,from:date)>=25 && (sum.spent>0 || sum.income>0) {key="review"}
            else{return false}
        }else if sum.spent>=plan.target {key="limit"}
        else if sum.spent*5>=plan.target*4 {key="near"}
        else{return false}
        let id="money-"+ymd(date).prefix(7)+"-"+key
        guard studio.checked[id]==nil else{return false}
        noteOnce(id,date)
        moneyReply(at:date)
        return true
    }
}
struct MoneySettings:View{
    @EnvironmentObject var s:Store
    @State private var draft:MoneyPlan
    @State private var amount:String
    @State private var removing=false
    init(initial:MoneyPlan) {
        _draft=State(initialValue:initial)
        _amount=State(initialValue:initial.target>0 ? money(initial.target):"")
    }
    var target:Int {validPrice(amount) ?? 0}
    var body:some View{
        let totals=s.totals(at:Date())
        let n=totals.progress(draft)
        VStack{
            ScrollView {
                VStack(alignment:.leading,spacing:5){
                    ModeRow(titles:s.en ? ["Spending limit","Save money"]:["控制支出","攒钱"],selection:Binding(get:{draft.saving ? 1:0},set:{draft.saving=$0==1}))
                    HStack{
                        Text(draft.saving ? s.tr("本月结余","Net this month"):s.tr("本月个人支出","Personal spending"))
                            .font(.system(size:13)).foregroundStyle(Color.sub)
                        Spacer()
                        if !s.active(draft.track) {Label(s.tr("已暂停","Paused"),systemImage:"pause.fill").font(.caption)}
                    }.padding(.top,23)
                    Text("¥ "+money(n)).font(.system(size:30,weight:.medium)).monospacedDigit()
                    if target>0 {
                        ProgressView(value:min(1,max(0,Double(n)/Double(target)))).tint(.ink).padding(.vertical,9)
                        let gap=target-n
                        Text(draft.saving && gap==0 ? s.tr("已达标","Goal reached") : (draft.saving ? (gap>0 ? s.tr("还差 ","To go "):s.tr("超出目标 ","Above goal ")):(gap>=0 ? s.tr("还可支出 ","Available "):s.tr("超出上限 ","Over limit ")))+"¥"+money(abs(gap)))
                            .font(.system(size:12.5)).foregroundStyle(Color.sub)
                    }
                    HStack{Text(s.tr("收入 ","Income ")+"¥"+money(totals.income));Spacer();Text(s.tr("个人支出 ","Spent ")+"¥"+money(totals.spent))}
                        .font(.system(size:12.5)).padding(.top,15).padding(.bottom,21)
                    PaperRow(draft.saving ? s.tr("每月攒下","Save monthly"):s.tr("每月上限","Monthly cap")){
                        Text("¥")
                        TextField("0.00",text:$amount).textFieldStyle(.plain).monospacedDigit()
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                    }
                    TrackField(value:$draft.track)
                    Toggle(s.tr("启用计划","Active"),isOn:$draft.enabled).toggleStyle(PaperToggle())
                    if draft.enabled {
                        Toggle(draft.saving ? s.tr("Master 月末回顾与达标提醒","Master check-in and goal alert"):s.tr("Master 提醒我用到 80% 和 100%","Master nudges at 80% and 100%"),isOn:$draft.remind).toggleStyle(PaperToggle())
                    }
                }.padding(.top,4)
            }
            HStack{
                if s.studio.moneyPlan != nil { IconKey("trash",s.tr("删除计划","Delete plan"),16){removing=true} }
                Spacer()
                PaperCheck(ready:target>0){draft.target=target;s.studio.moneyPlan=draft;s.back()}
            }
        }.confirmationDialog(s.tr("移除计划，保留账本记录？","Remove this plan and keep the ledger?"),isPresented:$removing,titleVisibility:.visible){
            Button(s.tr("移除","Remove"),role:.destructive){s.studio.moneyPlan=nil;s.back()}
        }
    }
}
