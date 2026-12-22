import SwiftUI
struct WalletHome:View{
    @EnvironmentObject var s:Store
    @State var editor:MoneyAccount?
    @State var total=false
    @State var tab=0
    @State var query=""
    var body:some View{
        let sum=s.accounts.reduce(0){$0+s.balanceOf($1,at:s.now)}
        let claims=s.book.entries.filter{$0.stillDue>0}.reduce(0){$0+$1.stillDue}
        VStack{
            ChoiceBar(options:s.en ? ["Accounts","History","Manage"]:["账户","流水","管理"],index:$tab,equalWidth:true)
            if tab==0 {
                ScrollView{
                    VStack(alignment:.leading,spacing:13){
                        Text(s.tr("已记账户合计","Recorded accounts")).foregroundStyle(Color.sub).font(.caption)
                        Text("¥"+money(sum)).font(.system(size:26,weight:.medium)).monospacedDigit()
                        if claims>0{Button(s.tr("另有待收  ¥","Outstanding  ¥")+money(claims)){s.openTool(.named("balances"))}.font(.callout)}
                        ForEach(s.accounts){a in
                            let value=s.balanceOf(a,at:s.now)
                            Button{editor=a}label:{
                                VStack(alignment:.leading,spacing:6){
                                    HStack{
                                        Glyph(a.credit ? "creditcard":"wallet.bifold",17)
                                        Text(a.name);Spacer()
                                        Text("¥"+money(value)).monospacedDigit()
                                    }
                                    if let goal=a.goal,goal>0 {ProgressView(value:min(1,max(0,Double(value)/Double(goal))));Text(s.tr("储蓄目标 ","Goal ")+"¥"+money(goal)).font(.caption)}
                                    if a.credit,let bill=a.statement,let due=a.due {
                                        Text(s.tr("每月 \(bill) 日出账   \(due) 日还款","Statement \(bill)   Due \(due)")).font(.caption).foregroundStyle(Color.sub)
                                    }
                                }.padding(.vertical,10)
                            }
                        }
                        Line5(icon:"plus",text:s.tr("添加账户","Add account")){editor=MoneyAccount(name:"",opening:0)}
                    }.padding(.top,15)
                }
            }else if tab==1 {
                VStack{
                    SearchLine(find:$query)
                    ScrollView{LazyVStack(spacing:0){
                        ForEach(s.records(.finance).filter{(query.clean.isEmpty || $0.searchKey.localizedCaseInsensitiveContains(query.clean)) && ($0.kind == .expense || ["income","transfer"].contains($0.file?.desk ?? ""))}){m in
                            VStack(alignment:.leading,spacing:2){
                                Text(shortDate(m.date,s.en)).font(.caption).foregroundStyle(Color.sub)
                                CabinetRow(m:m)
                            }
                        }
                    }}
                }
            }else{
                ScrollView{
                    Line5(icon:"target",text:s.tr("财务计划","Money plan")){s.push(.screen(.moneyPlan))}
                    Line5(icon:"chart.pie",text:s.tr("分类预算","Budgets")){s.openTool(.named("budget"))}
                    Line5(icon:"arrow.left.arrow.right",text:s.tr("往来与报销","Splits & claims")){s.openTool(.named("balances"))}
                    Line5(icon:"repeat",text:s.tr("固定费用","Subscriptions")){s.openTool(.named("subscription"))}
                    Line5(icon:"calendar",text:s.tr("账单","Bills")){s.push(.desk("bill"))}
                }
            }
        }.sheet(item:$editor){a in
            AccountEditor(original:a).environmentObject(s)
        }
    }
}
struct AccountEditor:View {
    @EnvironmentObject var s:Store
    @Environment(\.dismiss) var dismiss
    let original:MoneyAccount
    @State var name=""
    @State var credit=false
    @State var amount=""
    @State var goal=""
    @State var bill=1
    @State var due=20
    var ok:Bool{
        !name.clean.isEmpty && !s.accounts.contains{$0.id != original.id && $0.name.folded==name.clean.folded} &&
        validPrice(amount) != nil && (credit || goal.clean.isEmpty || validPrice(goal) != nil)
    }
    var body:some View{
        VStack(spacing:9){
            HStack{Button(s.tr("取消","Cancel")){dismiss()};Spacer();Button(s.tr("保存","Save")){save()}.disabled(!ok)}
            PaperTitle(hint:s.tr("账户名称","Account name"),text:$name)
            Toggle(s.tr("信用卡","Credit card"),isOn:$credit).toggleStyle(PaperToggle())
            PaperField(credit ? s.tr("期初欠款","Opening debt"):s.tr("期初余额","Opening"),$amount)
            if credit {
                Stepper(s.tr("每月 \(bill) 日出账","Statement day \(bill)"),value:$bill,in:1...31)
                Stepper(s.tr("每月 \(due) 日还款","Due day \(due)"),value:$due,in:1...31)
            }else{PaperField(s.tr("储蓄目标","Goal"),$goal)}
        }.padding(24).frame(minWidth:290).onAppear{
            name=original.name;credit=original.credit;amount=money(abs(original.opening))
            goal=original.goal.map(money) ?? "";bill=original.statement ?? 1;due=original.due ?? 20
        }
    }
    func save(){
        guard ok,let value=validPrice(amount) else{return}
        let a=MoneyAccount(id:original.id,name:name.clean,opening:credit ? -value:value,credit:credit,statement:credit ? bill:nil,due:credit ? due:nil,goal:credit ? nil:validPrice(goal))
        var list=s.accounts
        if let i=list.firstIndex(where:{$0.id==a.id}){list[i]=a}else{list.append(a)}
        s.studio.wallets=list;dismiss()
    }
}
