import SwiftUI

struct MoneyAccount:Codable,Equatable,Identifiable {
    var id=UUID()
    var name:String
    var opening:Int
    var credit=false
    var statement:Int?
    var due:Int?
    var goal:Int?
}
struct MoneyMove:Codable,Equatable {
    var source:UUID?
    var destination:UUID?
    var recovered=0
    var returned=0
    var original:Int?
}
struct CashDraft {
    var mode=0
    var amount=""
    var category=0
    var from:UUID?
    var to:UUID?
    var title=""
    var addToStock:Bool?
    var date=Date()
    var peer=""
    var mine=""
    mutating func enter(_ key:String) {
        switch key{
        case "del":if !amount.isEmpty{amount.removeLast()}
        case "C":amount=""
        default:
            var v=amount+key
            if v=="." {v="0."}
            while v.count>1 && v.first=="0" && !v.hasPrefix("0.") {v.removeFirst()}
            if v.match(#"^\d{1,9}([.]\d{0,2})?$"#) != nil{amount=v}
        }
    }
}
extension Store{
    var accounts:[MoneyAccount]{studio.wallets ?? []}
    func balanceOf(_ account:MoneyAccount,at date:Date)->Int{
        var total=account.opening
        for m in book.entries where m.date<=date {
            guard let move=m.moneyMove else{continue}
            if move.source==account.id{
                total -= m.paid ?? move.original ?? m.cents ?? 0
                total += move.returned + (m.settled==true ? m.outstanding:move.recovered)
            }
            if move.destination==account.id {total += m.cents ?? 0}
        }
        return total
    }
    func budgetLimit(at day:Date)->Int?{
        let plans=book.entries.filter{m in m.file?.desk=="budget" && Calendar.current.isDate(m.date,equalTo:day,toGranularity:.month)}
        if let a=plans.last(where:{["all","全部"].contains($0.text.folded)}){return a.cents}
        if let plan=studio.moneyPlan,!plan.saving,plan.enabled,active(plan.track),plan.target>0{return plan.target}
        let limits=Dictionary(grouping:plans,by:{$0.text.folded}).values.compactMap{$0.last?.cents}
        return limits.isEmpty ? nil:limits.reduce(0,+)
    }
    func recordCash(_ d:CashDraft,label:String)->Item?{
        guard let value=validPrice(d.amount),value>0,(0...2).contains(d.mode) else{return nil}
        if let src=d.from,!accounts.contains(where:{$0.id==src}){return nil}
        if d.mode==2{
            guard let dest=d.to,d.from != nil,d.from != dest,accounts.contains(where:{$0.id==dest}) else{return nil}
        }
        var amount=value
        if d.mode==0 && !d.peer.clean.isEmpty {
            guard let share=d.mine.isEmpty ? (value+1)/2:validPrice(d.mine),share>=0,share<value else{return nil}
            amount=share
        }
        let info=Detail(desk:["expense","income","transfer"][d.mode],tag:label)
        let name=d.title.clean.isEmpty ? label:d.title.clean
        let move=MoneyMove(source:d.mode==1 ? nil:d.from,destination:d.mode==1 ? d.from:d.mode==2 ? d.to:nil)
        return Item(kind:d.mode==0 ? .expense:.finance,text:name,date:d.date,mine:true,person:amount<value ? canon(d.peer):"",cents:amount,file:info,restricted:true,paid:amount<value ? value:nil,settled:amount<value ? false:nil,moneyMove:move,inventoryEnabled:d.mode==0 ? d.addToStock:nil)
    }
    func recoverCash(_ id:UUID,_ value:Int,refund:Bool)->Bool{
        guard var row=item(id),row.kind == .expense,value>0 else{return false}
        var move=row.moneyMove ?? MoneyMove()
        if refund {
            guard value<=(row.cents ?? 0) else{return false}
            if move.original==nil {move.original=row.cents}
            row.cents=(row.cents ?? 0)-value;move.returned+=value
        }else{
            guard value<=row.stillDue else{return false}
            move.recovered+=value
            row.settled=move.recovered==row.outstanding
        }
        row.moneyMove=move
        let event=Milestone(stage:refund ? 1:0,date:now,note:money(value))
        row.milestones=(row.milestones ?? [])+[event]
        saveRecord(row);return !storageFailed
    }
}
extension Item{
    var stillDue:Int{settled==true ? 0:max(0,outstanding-(moneyMove?.recovered ?? 0))}
}
struct LedgerHome:View {
    @EnvironmentObject var s:Store
    @State var form=CashDraft()
    @State var view=0
    @State var extras=false
    @State var wallet=false
    @State var hidden=false
    @State var detail:UUID?
    @State var rebate=""
    @State var refund=false
    var choices:[String]{
        if form.mode==0{return s.en ? ["Dining","Transit","Shopping","Home","Other"]:["餐饮","交通","购物","居家","其他"]}
        if form.mode==1{return s.en ? ["Salary","Gift","Part-time","Other"]:["工资","礼金","兼职","其他"]}
        return [s.tr("转账","Transfer")]
    }
    var category:String{choices.indices.contains(form.category) ? choices[form.category]:choices[0]}
    var cutoff:Date{sameDay(s.now,Date()) ? max(s.now,Date()):s.now}
    var rows:[Item]{
        let date=cutoff
        return s.book.entries.filter{m in
            (m.kind == .expense || ["income","transfer"].contains(m.file?.desk ?? "")) && sameDay(m.date,s.now) && m.date<=date
        }.sorted{$0.date>$1.date}
    }
    func display(_ n:Int)->String{hidden ? "••••":"¥"+money(n)}
    func number(_ title:String,_ n:Int?,_ k:Int)->some View{
        Button{view=view==k ? 0:k;detail=nil}label:{
            VStack(alignment:k==1 ? .leading:.trailing,spacing:4){
                Text(title).font(.caption).foregroundStyle(Color.sub)
                Text(n.map(display) ?? "—").font(.system(size:23,weight:.medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            }.frame(maxWidth:.infinity,alignment:k==1 ? .leading:.trailing)
        }
    }
    var body:some View {
        let limit=s.budgetLimit(at:s.now)
        let spent=s.totals(at:cutoff).spent
        let list=rows
        Group{
            if wallet {WalletHome()}
            else {
                GeometryReader{geo in
                let compact=geo.size.height<554
                ScrollView{
                    VStack(spacing:compact ? 4:10){
                        HStack{
                            number(s.tr("今日支出","Spent today"),list.filter{$0.kind == .expense}.compactMap(\.cents).reduce(0,+),1)
                            if let limit{number(s.tr("本月剩余","Budget left"),limit-spent,2)}
                            else{Button(s.tr("设置预算","Set budget")){s.push(.screen(.moneyPlan))}.font(.callout)}
                        }.padding(.top,12)
                        if let limit,limit>0{
                            GeometryReader{g in
                                Capsule().fill(Color.fog).overlay(alignment:.leading){Capsule().fill(Color.ink).frame(width:g.size.width*min(1,CGFloat(spent)/CGFloat(limit)))}
                            }.frame(height:4)
                        }
                        if view==2{
                            HStack{Text(s.tr("本月支出","This month"));Spacer();Text(display(spent))}.frame(height:38)
                            budgetDetails
                            Button(s.tr("调整预算","Adjust budget")){s.push(.screen(.moneyPlan))}
                        }else{
                            VStack(spacing:0){
                                ForEach(list.prefix(view==1 ? list.count:(compact ? 1:2))){m in line(m)}
                                if list.isEmpty{Text(s.tr("今天还没有流水","No transactions today")).foregroundStyle(Color.sub).font(.caption)}
                            }.frame(minHeight:compact ? 42:78)
                        }
                        if view==1 || view==2{
                            ChipButton(s.tr("收起","Close")){view=0;detail=nil}
                        }else{
                            entry
                        }
                    }.padding(.bottom,12)
                }
                }
            }
        }.portalHeader(icon:wallet ? "keyboard":"wallet.bifold",label:s.tr("账户与管理","Accounts")){wallet.toggle()}
        .onAppear{form=s.ledgerInput;if form.from==nil {form.from=s.studio.recentWallet}}
        .onChange(of:form.amount){_,_ in s.ledgerInput=form}
        .onDisappear{s.ledgerInput=form}
    }
    var budgetDetails:some View{
        let month=s.book.entries.filter{Calendar.current.isDate($0.date,equalTo:s.now,toGranularity:.month)}
        let group=Dictionary(grouping:month.filter{$0.kind == .expense && $0.date<=cutoff},by:{($0.file?.tag ?? "").clean})
        return ForEach(group.keys.sorted(),id:\.self){key in
            let used=(group[key] ?? []).compactMap(\.cents).reduce(0,+)
            let budget=month.last{$0.file?.desk=="budget" && $0.text.folded==key.folded}?.cents
            HStack{
                Text(key.isEmpty ? s.tr("其他","Other"):key)
                Spacer()
                Text(budget.map{s.tr("剩余 ","Left ")+display($0-used)} ?? display(used))
            }.font(.callout).frame(minHeight:34)
        }
    }
    func line(_ m:Item)->some View{
        let transfer=m.file?.desk=="transfer"
        return VStack(spacing:4){
            Button{detail=detail==m.id ? nil:m.id;rebate="";refund=m.stillDue==0}label:{
                HStack{
                    Glyph(transfer ? "arrow.left.arrow.right":m.kind == .expense ? "arrow.up.right":"arrow.down.left",14)
                    Text(m.display(s.en)).lineLimit(1);Spacer()
                    Text((transfer ? "":m.kind == .expense ? "−":"+")+display(m.cents ?? 0)).monospacedDigit()
                }.font(.system(size:13.5)).frame(minHeight:38)
            }.modifier(Portable(item:m))
            if detail==m.id {
                if m.kind == .expense {
                    if m.supply != nil {
                        Button{s.openSupply(m.id)}label:{
                            HStack{Glyph("shippingbox",13);Text(s.tr("库存 ","In stock ")+String(m.supplyLeft));Spacer()
                                if m.lossValue>0 {Text(s.tr("损失 ","Lost ")+display(m.lossValue))}
                            }.frame(minHeight:40)
                        }
                    }
                    if m.stillDue>0 {
                        HStack{Text(m.person);Spacer();Text(s.tr("待收 ","Due ")+display(m.stillDue))}.font(.caption)
                        ChoiceBar(options:s.en ? ["Repaid","Refund"]:["收回垫付","我的退款"],index:Binding(get:{refund ? 1:0},set:{refund=$0==1}),equalWidth:true)
                    }
                    HStack{
                        TextField(refund ? s.tr("退款金额","Refund"):s.tr("收回金额","Repayment"),text:$rebate).textFieldStyle(.plain)
                        Button(s.tr("确认","Apply")){
                            if s.recoverCash(m.id,validPrice(rebate) ?? 0,refund:refund){rebate="";detail=nil}
                        }.disabled((validPrice(rebate) ?? 0)<=0 || (validPrice(rebate) ?? 0)>(refund ? m.cents ?? 0:m.stillDue))
                    }.frame(height:38)
                    ForEach(m.milestones ?? []){step in
                        HStack{Text(shortDate(step.date,s.en));Text(step.stage==1 ? s.tr("退款","Refund"):s.tr("收回","Repaid"));Spacer();Text(hidden ? "••••":step.note)}.font(.caption)
                    }
                }
                HStack{
                    if !transfer {Button(s.tr("编辑","Edit")){s.editRecord(m)}}
                    Spacer()
                    Button(s.tr("关联","Link")){s.push(.screen(.related(m.id)))}
                }.font(.caption).frame(height:32)
            }
        }
    }
    var entry:some View{
        VStack(spacing:8){
            HStack(spacing:10){
                ChoiceBar(options:s.en ? ["Out","In","Move"]:["支出","收入","转账"],index:Binding(get:{form.mode},set:{i in form.mode=i;form.category=0;form.peer="";form.mine=""}))
                Spacer()
                Text(hidden ? "••••":"¥"+(form.amount.isEmpty ? "0":form.amount)).font(.system(size:24,weight:.medium)).monospacedDigit().minimumScaleFactor(0.52).lineLimit(1)
            }
            if form.mode != 2{
                HStack(spacing:3){ForEach(choices.indices,id:\.self){i in
                    Button{form.category=i}label:{
                        VStack(spacing:6){
                            Glyph(form.mode==0 ? ["fork.knife","tram","bag","house","ellipsis"][i]:["briefcase","gift","laptopcomputer","ellipsis"][i],16)
                            Text(choices[i]).font(.system(size:11)).lineLimit(1).minimumScaleFactor(0.74)
                        }.frame(maxWidth:.infinity,minHeight:53).background(form.category==i ? Color.fog:Color.clear,in:RoundedRectangle(cornerRadius:12))
                    }
                }}
            }
            HStack{
                accountPicker($form.from)
                if form.mode==2{Glyph("arrow.right",13);accountPicker($form.to)}
                Spacer()
                IconKey(hidden ? "eye.slash":"eye",s.tr("隐藏金额","Privacy"),14){hidden.toggle()}
                IconKey(extras ? "chevron.up":"ellipsis",s.tr("详情","Details"),16){extras.toggle()}
            }
            if form.mode==2 && s.accounts.count<2 {Button(s.tr("添加账户","Add accounts")){wallet=true}}
            let product=form.mode==0 && [2,3].contains(form.category)
            if product || extras {
                TextField(product ? s.tr("商品名","Item name"):s.tr("备注","Name"),text:$form.title)
                    .textFieldStyle(.plain).frame(minHeight:37).onChange(of:form.title){_,_ in form.addToStock=nil}
                if form.mode==0,!form.title.clean.isEmpty,form.peer.clean.isEmpty,
                   let lot=SupplyLot.parse(form.title,force:true) {
                    let auto=SupplyLot.parse(form.title) != nil
                    Toggle(s.tr("库存  ","Inventory  ")+String(lot.count)+(s.en ? "":lot.unit),isOn:Binding(get:{form.addToStock ?? auto},set:{form.addToStock=$0})).toggleStyle(PaperToggle())
                }
            }
            if extras {
                PaperDate(date:$form.date)
                if form.mode==0 {
                    PaperField(s.tr("垫付给","Shared with"),$form.peer)
                    if !form.peer.clean.isEmpty{PaperField(s.tr("我的份额","My share"),$form.mine)}
                }
            }
            keypad
        }
    }
    func accountPicker(_ id:Binding<UUID?>)->some View{
        Menu{
            Button(s.tr("未指定","None")){id.wrappedValue=nil}
            ForEach(s.accounts){a in Button(a.name){id.wrappedValue=a.id}}
            Button(s.tr("管理账户","Accounts")){wallet=true}
        }label:{
            HStack{Text(s.accounts.first{$0.id==id.wrappedValue}?.name ?? s.tr("账户","Account")).lineLimit(1);Glyph("chevron.down",9)}
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).font(.callout).frame(maxWidth:99,alignment:.leading)
    }
    var keypad:some View{
        HStack(spacing:5){
            VStack(spacing:5){
                ForEach([["7","8","9"],["4","5","6"],["1","2","3"],[".","0","00"]],id:\.self){row in HStack(spacing:5){ForEach(row,id:\.self){k in key(k)}}}
            }
            VStack(spacing:5){
                key("del");key("C")
                let ok=s.recordCash(form,label:category) != nil
                Button{record()}label:{Glyph("checkmark",20,.medium).frame(width:66,height:97).foregroundStyle(Color.white).background(Color.ink,in:RoundedRectangle(cornerRadius:11))}.disabled(!ok).opacity(ok ? 1:0.45).accessibilityLabel(s.tr("记一笔","Save"))
            }.frame(width:66)
        }
    }
    func key(_ k:String)->some View{
        Button{form.enter(k)}label:{
            Group{if k=="del"{Glyph("delete.left",16)}else{Text(k).font(.system(size:19))}}
                .frame(maxWidth:.infinity,minHeight:46).background(Color.fog,in:RoundedRectangle(cornerRadius:11))
        }
    }
    func record(){
        if !extras {form.date=s.now}
        guard let row=s.recordCash(form,label:category) else{return}
        s.commitTool(row)
        guard !s.storageFailed else{return}
        s.studio.recentWallet=form.from;form=CashDraft(from:form.from);extras=false;detail=nil
    }
}
