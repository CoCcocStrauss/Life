import SwiftUI

// Keep navigation separate from write receipts. Store only a whitelisted
// destination, so a message can always reopen the corresponding native page.
enum ChatDoor:String,CaseIterable {
    case health,body,doctor,measure,ledger,money,wardrobe,stock,people,journal,media,wish,saved,place,application,trip,build
    var info:(cn:String,en:String,icon:String,panel:Panel){
        switch self {
        case .health:("健康管理","Health plan","figure.run",.screen(.health))
        case .body:("身体感受","Body","heart",.screen(.family("symptom")))
        case .doctor:("就医","Visits","stethoscope",.screen(.family("doctor")))
        case .measure:("指标","Metrics","waveform.path.ecg",.screen(.family("measure")))
        case .ledger:("账本","Ledger","creditcard",.section(.finance))
        case .money:("省钱计划","Savings plan","banknote",.screen(.moneyPlan))
        case .wardrobe:("衣柜","Wardrobe","tshirt",.screen(.family("closet")))
        case .stock:("库存","Inventory","shippingbox",.screen(.family("stock")))
        case .people:("好友簿","Friends","person.2",.section(.people))
        case .journal:("日记","Journal","book",.list(.journal))
        case .media:("豆花","Douhua","books.vertical",.screen(.family("media")))
        case .wish:("心愿","Wishes","heart",.section(.wish))
        case .saved:("收藏","Saved","bookmark",.section(.clips))
        case .place:("地点簿","Places","map",.section(.places))
        case .application:("申请追踪","Applications","briefcase",.list(.application))
        case .trip:("旅行筹备","Trips","suitcase",.desk("trip"))
        case .build:("自建工具","Build a tool","plus.square.dashed",.screen(.builder(nil,[])))
        }
    }
    static func find(_ name:String)->Self? {
        if let result=allCases.first(where:{$0.info.cn==name || $0.info.en.folded==name}){return result}
        return ["健康计划":.health,"账单":.ledger,"收藏夹":.saved,"心愿单":.wish,"书影音":.media,"旅行":.trip,"库存管理":.stock,"好友":.people,"supplies":.stock,"wishlist":.wish,"closet":.wardrobe,"media":.media][name]
    }
}
extension Store {
    func openDoor(_ door:ChatDoor){
        switch door {
        case .trip:openTool(.named("trip"))
        default:panel=door.info.panel
        }
    }
    func doorReply(_ door:ChatDoor,from d:Dialogue){
        var next=Dialogue(topic:"door",lastMessage:d.lastMessage)
        next.turn=d.turn
        let line=Item(kind:.chat,text:door.info.cn,english:door.info.en,restricted:true,doorID:door.rawValue)
        next.lastReply=line.id
        var copy=book;copy.dialogue=next;copy.entries.append(line);book=copy
        openDoor(door)
    }
    func changeCondition(_ row:Item,stage:Int){
        guard row.file?.desk=="symptom",!row.done,(0...3).contains(stage) else{return}
        reviseFromChat(row){
            var edited=row
            edited.milestones=(row.milestones ?? [])+[Milestone(stage:stage,date:now,note:"")]
            if stage==3 {edited.done=true;edited.completed=now}
            saveRecord(edited)
        }
    }
    func useInChat(_ row:Item,lost:Bool){
        guard row.supplyLeft>0 else{return}
        reviseFromChat(row){useSupply(row.id,lost:lost)}
    }
    func changePlace(_ row:Item){
        guard let desk=row.file?.desk,desk=="go" || desk=="went" else{return}
        reviseFromChat(row){
            let visited=desk=="go"
            var changed=row;changed.done=visited;changed.completed=visited ? now:nil
            changed.file?.desk=visited ? "went":"go"
            saveRecord(changed)
        }
    }
    func offerStockChange(_ row:Item,lost:Bool,_ d:Dialogue){
        guard row.supplyLeft>0,let supply=row.supply else{return}
        var next=Dialogue(topic:"stockChange",queued:row,beforeReview:row,filingOrigin:d.lastMessage,lastMessage:d.lastMessage)
        next.query=lost ? "lost":"used"
        if let id=d.lastMessage {update(id){$0.restricted=true}}
        let value=row.nextCost.map{"¥"+money($0)} ?? tr("价格未知","unknown price")
        let name=supply.name+"  ×1"
        respond(lost ? "\(name) 丢失，损失 \(value)？":"用掉 \(name)？",lost ? "Mark \(name) lost for \(value)?":"Use \(name)?",next,buttons:["yes","no"])
    }
    func stockRequest(_ raw:String,_ action:String?,_ d:inout Dialogue)->Bool{
        let q=raw.speech
        if d.topic=="stockChoice",let ids=d.matches {
            if action=="no" || ["算了","不记了","取消","cancel","no"].contains(q){respond("好。","Okay.",Dialogue());return true}
            let v=q.dropPattern(#"^(?:第|the )|(?:个|件|批|笔)$"#)
            if let position=Moment.number(v),position>0,position<=min(5,ids.count),let batch=item(ids[position-1]),batch.supplyLeft>0 {
                offerStockChange(batch,lost:d.query=="lost",d);return true
            }
        }
        if d.topic=="stockChange",let before=d.beforeReview {
            let approved=action=="yes" || MeetupWords.affirmative(q)
            let cancel=action=="no" || ["算了","不记了","取消","cancel","no"].contains(q)
            let lost=d.query=="lost",origin=d.filingOrigin
            d.queued=nil;d.beforeReview=nil;d.topic="";d.filingOrigin=nil;d.query=nil
            if cancel{respond("库存没动。","Stock unchanged.",d);return true}
            if approved {
                guard item(before.id)==before,useSupply(before.id,lost:lost),let after=item(before.id) else{
                    respond("这批库存变过了，再看一下？","That batch changed. Check it again?",d);return true
                }
                d.source=after.id;d.topic="record";d.filingOrigin=origin
                d.undo=Correction(original:before,saved:after)
                respond("还剩 \(after.supplyLeft)。","\(after.supplyLeft) left.",d,filed:[after.id],compact:true)
                return true
            }
        }
        guard action==nil,!d.listening,let match=raw.match(#"^(?:我|刚刚|刚才|刚|今天|不小心|把|我把|库存|标记|[ ：:])*(丢了|弄丢了|丢失了?|用掉了?|用完了|消耗了?|lost |used )\s*(.{1,38}?)[。！!]*$"#),
              !q.hasAny(["？","?","可能","好像","没","不是","假设","如果"]) else{return false}
        let loss=match[1].hasAny(["丢","lost"])
        let title=match[2].clean
        guard let lot=SupplyLot.parse(title,force:true) else{return false}
        let matches=inventory.filter{$0.supplyLeft>0 && $0.supply?.name.folded==lot.name.folded}
        guard !matches.isEmpty else{return false}
        guard lot.count==1 else{
            respond("同一批有多件，点进库存逐件改。","Open inventory to change multiple items.",d)
            openSupply(matches[0].id);return true
        }
        if matches.count==1{offerStockChange(matches[0],lost:loss,d)}
        else{
            if let id=d.lastMessage{update(id){$0.restricted=true}}
            let picks=matches.prefix(5).enumerated().map{i,m in
                "\(i+1)   "+shortDate(m.date,en)+"   "+(m.nextCost.map{"¥"+money($0)} ?? "—")
            }.joined(separator:"\n")
            let next=Dialogue(topic:"stockChoice",query:loss ? "lost":"used",matches:matches.map(\.id),lastMessage:d.lastMessage)
            respond("是哪一批？\n"+picks,"Which batch?\n"+picks,next,buttons:["no"])
        }
        return true
    }
}

extension Dialogue {
    var shoppingReview:Item? {
        guard topic=="captureReview",choices==["yes","no"],let row=queued,row.kind == .expense,row.paid==nil,row.cents != nil,
              SupplyLot.parse(row.text) != nil else{return nil}
        return row
    }
}
struct ShoppingCheck:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    let row:Item
    let replyID:UUID
    var body:some View {
        let enabled=row.inventoryEnabled != false
        HStack(spacing:8){
            Glyph("creditcard",17)
            VStack(alignment:.leading,spacing:6){
                Text(row.text).font(.system(size:14,weight:.medium)).lineLimit(2)
                Button{
                    guard s.lastLine?.id==replyID,s.thread.shoppingReview?.id==row.id else{return}
                    s.book.dialogue?.queued?.inventoryEnabled = !enabled
                }label:{
                    Label(s.tr("同步库存","Add to inventory"),systemImage:enabled ? "checkmark.circle.fill":"circle")
                        .font(.system(size:12)).frame(minHeight:28)
                }
            }
            Spacer(minLength:1)
            Text("¥"+money(row.cents ?? 0)).monospacedDigit().font(.system(size:14,weight:.semibold))
            ConfirmPair(submit:submit)
        }.foregroundStyle(colors.text).padding(.leading,8).padding(.vertical,6)
    }
    func submit(_ key:String){
        guard s.lastLine?.id==replyID,s.thread.shoppingReview?.id==row.id else{return}
        s.send(key)
    }
}
