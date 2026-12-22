import SwiftUI

struct ShortWord:Equatable{
    var id:String
    var text:String
    var amount=""
    var tool:UUID?
}
extension Store{
    static let lexicon:[String:[String]]=[
        "expense":["钱","记账","pay","spent"],"journal":["记","日记","journal"],"task":["待办","todo"],
        "symptom":["感受","body"],"medicine":["用药","med"],"activity":["运动","move"],"mood":["心情","mood"],
        "reading":["书","book"],"film":["电影","film"],"music":["音乐","music"],"buy":["想买","wish"],
        "decision":["决定","decide"],"sleep":["睡眠","sleep"],"therapy":["咨询","therapy"],"doctor":["就医","visit"],
        "loan":["借款","loan"],"closet":["衣柜","closet"],"go":["想去","place"],"letter":["信","letter"]]
    var commandNames:[String]{Self.lexicon.values.flatMap{$0}}
    func splitDinner(_ raw:String)->Item?{
        let cn=raw.match(#"^([^0-9，,。?？\n]{1,26}?)\s*[¥￥]?(\d{1,10}(?:\.\d{1,2})?)\s*元?[,， ]+\s*我[和跟]([^，,。?？\n]{1,14}?)\s*(?:平分|各一半|AA)[,， ]+\s*我(?:先付|付的|垫付|垫的)了?[。！!]?$"#)
        let eng=raw.match(#"^([^0-9,\n?]{1,26}?)\s+[¥￥]?(\d{1,10}(?:\.\d{1,2})?)\s*,\s*split with ([^,\n?]{1,30}?),\s*I paid[.!]?$"#)
        guard let p=cn ?? eng,let paid=validPrice(p[2]),paid>1,!p[1].clean.isEmpty,!p[3].clean.isEmpty else{return nil}
        return Item(kind:.expense,text:p[1].clean,date:now,mine:true,person:canon(p[3].clean),cents:(paid+1)/2,file:Detail(desk:"expense"),restricted:true,paid:paid,settled:false)
    }
    func shortWord(_ raw:String)->ShortWord?{
        let s=raw.clean
        if s.isEmpty || s.contains("\n"){return nil}
        if let parts=s.match(#"^(?:钱|记账|pay\s+|spent\s+)\s*[¥￥]?(\d{1,10}(?:[.,]\d{1,2})?)\s*元?\s*([^\d.,].*)?$"#),validPrice(parts[1]) != nil{
            return ShortWord(id:"expense",text:parts[2].clean,amount:parts[1])
        }
        for tool in activeTools{
            for alias in [tool.name,tool.alias] where !alias.isEmpty && s.folded.hasPrefix(alias.folded+" "){
                return ShortWord(id:tool.name,text:String(s.dropFirst(alias.count)).clean,tool:tool.id)
            }
        }
        guard let i=s.firstIndex(where:\.isWhitespace) else{return nil}
        let first=String(s[..<i]).folded
        guard let pair=Self.lexicon.first(where:{$0.value.contains(first)}) else{return nil}
        if pair.key=="expense"{return nil}
        return ShortWord(id:pair.key,text:String(s[i...]).clean)
    }
    func wordName(_ draft:ShortWord)->String{
        if draft.tool != nil{return draft.id}
        if draft.id=="task"{return Kind.task.title(en)}
        return Desk.named(draft.id).title(en)
    }
    func reviewWord(_ d:ShortWord){
        quickSource=composer;seedPrice=d.amount
        if let tool=d.tool {panel = .screen(.customEntry(tool,nil,d.text))}
        else if d.id=="task"{
            let moment=Moment(d.text,now:now)
            composeSeed=moment.rest.clean.isEmpty ? d.text:moment.rest.clean
            seedTime=moment.clock ?? ""
            panel = .plan(nil,nil,moment.date,nil)
        }else{panel = .entry(d.id,nil,d.text)}
    }
}
struct WordPreview:View{
    @EnvironmentObject var s:Store
    @ObservedObject var draft:ChatDraft
    var body:some View{
        if let d=s.shortWord(draft.text),!s.skipSyntax,s.editKind == .chat{
            HStack{
                Button{s.reviewWord(d)}label:{
                    Glyph("arrow.turn.down.right",13);Text(s.wordName(d)).fontWeight(.medium)
                    if !d.amount.isEmpty{Text("¥"+d.amount)}
                    Text(d.text).lineLimit(1);Spacer();Glyph("chevron.right",11)
                }
                IconKey("xmark",s.tr("仅聊天","Just chat"),12){s.skipSyntax=true}
            }.padding(.horizontal,18).font(.system(size:12))
        }
    }
}
struct WordStrip:View{
    @EnvironmentObject var s:Store
    @Binding var choose:Bool
    var body:some View{
        ScrollView(.horizontal,showsIndicators:false){
            HStack(spacing:6){
                ForEach(["expense","symptom","activity","mood","medicine","task","journal","reading","film","music"],id:\.self){id in
                    Button(s.wordName(ShortWord(id:id,text:""))){
                        s.editKind = .chat
                        let e=Store.lexicon[id]!
                        s.composer=(s.en ? e.last!:e.first!)+" "+s.composer
                        s.skipSyntax=false;choose=false
                    }.padding(.horizontal,11).frame(height:31).background(Color.fog,in:Capsule())
                }
                ForEach(s.activeTools){t in Button(t.name){
                    s.editKind = .chat;s.composer=t.name+" "+s.composer;s.skipSyntax=false;choose=false
                }.padding(.horizontal,11).frame(height:31).background(Color.fog,in:Capsule())}
            }.font(.system(size:12)).padding(.horizontal,14)
        }.frame(height:36)
    }
}


extension Store {
    // This parser requires both an actual meal and explicit two-way payment language.
    func sharedMeal(_ text:String)->Item? {
        let v=text.speech
        guard !text.hasAny(["?","？"]),!v.hasAny(["吗","打算","明天","没去","想去","计划","假如","maybe","will ","tomorrow","would ","没有","多人","三人","三个","3人","还有","他们","她们"]) else{return nil}
        let compact=text.clean.replacingOccurrences(of:#"[，,。](?:好贵啊?|有点贵|太贵了|真贵)[，,。]?(?=花了|一共)"#,with:"，",options:.regularExpression)
        let cn=compact.match(#"^(今天|昨天|昨晚|今晚)?(?:我)?(?:和|跟|与)\s*([^，,。&、\s]{1,14}?)\s*(?:一起)?(?:去|在|出去)?((?:吃|喝|聚餐|早餐|午餐|晚餐|晚饭|午饭|早饭|咖啡|火锅|在|去|到)[^，,。0-9]{0,35}?)[，,。 ]*(?:一共|总共|花了)?[¥￥]?\s*(\d{1,10}(?:\.\d{1,2})?)\s*元?\s*(.{1,30})$"#)
        let enMatch=v.match(#"^(today|yesterday)?[ ,]*(?:i had )?(breakfast|lunch|dinner|coffee) with ([^,0-9&]{1,25})[ ,]+[¥￥]?(\d{1,10}(?:\.\d{1,2})?)[ ,]+(.{1,34})$"#)
        guard let a=cn ?? enMatch,let total=validPrice(a[4]),total>1 else{return nil}
        let who=(cn==nil ? a[3]:a[2]).clean
        let meal=(cn==nil ? a[2]:a[3]).clean
        let tail=a[5].folded
        guard tail.match(#"\d"#)==nil,!tail.hasAny(["别记","不要记","不记","假设","假如","如果"]) else{return nil}
        guard !who.hasAny(["和","跟","以及"," and "]),!who.isEmpty,meal.hasAny(["吃","饭","午餐","早餐","晚餐","聚餐","咖啡","喝","火锅","餐厅","breakfast","dinner","lunch","coffee"]),
              tail.hasAny(["我付","我先付","我垫","i paid"]),tail.hasAny(["平分","aa","各一半","split"]),!tail.hasAny(["不是","没付","还我","给我","结清","not ","还了"]) else{return nil}
        let date=a[1].hasAny(["昨天","昨晚","yesterday"]) ? shiftDay(now,-1):now
        let label=cn==nil ? meal.capitalized:meal
        let person=canon(cn==nil ? (text.match(#"with ([^,0-9&]{1,25})[ ,]+"#)?[1].clean ?? who):who)
        return Item(kind:.expense,text:label,date:date,mine:true,person:person,cents:(total+1)/2,file:Detail(desk:"expense",tag:tr("餐饮","Dining")),restricted:true,paid:total,settled:false)
    }
    func proposeMeal(_ bill:Item,input:UUID){
        var d=Dialogue(topic:"captureReview",lastMessage:input)
        if let duplicate=book.entries.first(where:{$0.kind == .expense && $0.person.folded==bill.person.folded && sameDay($0.date,bill.date) && $0.text==bill.text && $0.paid==bill.paid && $0.cents==bill.cents}){
            d.source=duplicate.id
            respond("这笔已经记过了。","This payment is already saved.",d,buttons:["read"],reference:duplicate.id);return
        }
        let visits=meetings(bill.person).filter{!$0.hidden && sameDay($0.date,bill.date) && $0.mentions("餐饮")}
        guard visits.count<=1,let paid=bill.paid,let share=bill.cents else{saveFromChat(bill,d,ask:true);return}
        let visit=visits.first ?? Item(kind:.people,text:bill.text,date:bill.date,mine:true,person:bill.person,stage:2,file:Detail(desk:"visit"))
        var expense=bill;expense.tied=[visit.id]
        if book.automaticFiling != false,visits.isEmpty,let raw=item(input)?.text,
           let mood=PersonalReading.clauses(raw).last(where:PersonalReading.mood){
            let feeling=Item(kind:.mood,text:mood,date:bill.date,mine:true,file:Detail(desk:"mood"),restricted:true,tied:[visit.id])
            reviewFiling([visit,expense,feeling],origin:input,
                         cn:"和\(bill.person)这顿你先付了 ¥\(money(paid))，每人 ¥\(money(share))。心情也一起留着吗？",
                         english:"You paid ¥\(money(paid)) for two, ¥\(money(share)) each. Keep the mood too?")
            return
        }
        d.queued=expense;d.meal=visit;d.existingMeal = !visits.isEmpty;d.filingOrigin=input
        let label=visits.isEmpty ? "一起记到见面和账本？":"关联到「\(visit.text)」？"
        let ask=visits.isEmpty ? "Save the meetup and payment?":"Link it to “\(visit.text)”?"
        respond("和 \(bill.person) 的这顿你付了 ¥\(money(paid))，自己这份 ¥\(money(share))。"+label,"You paid ¥\(money(paid)) with \(bill.person). Your share is ¥\(money(share)). "+ask,d,buttons:["yes","no"])
    }
    func recordMeal(_ bill:Item,visit:Item,dialogue:Dialogue){
        var d=dialogue
        let existing=d.existingMeal==true
        d.meal=nil;d.existingMeal=nil;d.queued=nil
        guard item(bill.id)==nil,existing ? item(visit.id)==visit:item(visit.id)==nil else{
            respond("约见改过了，请再核对一次。","This meetup has changed. Please check it again.",d);return
        }
        var b=book
        if !existing {b.entries.append(visit)}
        b.entries.append(bill);book=b
        guard error==nil else{respond("没能写入本机。","I couldn't save those records.",d);return}
        d.undo=Correction(original:nil,saved:bill,createdVisit:existing ? nil:visit)
        d.source=bill.id;d.scope = .expense;d.topic="record"
        respond("记好了。还要收回 ¥\(money(bill.outstanding))。","Saved. ¥\(money(bill.outstanding)) remains to collect.",d,buttons:["read","undo"],reference:bill.id,filed:[visit.id,bill.id])
    }
}
