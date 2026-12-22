import Foundation

enum ChatVoice {
    // A partial response must never expose a tools claim or a model control token.
    static let claims=["已经安排好了","已经添加到","已为你","已记入","已经记到","我已经查到","我查到你","你的记录显示","已帮你","已加入待办","我记到","我会帮你提醒","i added it","i have scheduled","i’ve scheduled","i found in your","i logged","i saved","i have added","i’ve booked","i booked","我陪你吃","我陪你去","我跟你去","我帮你问","我替你问","我给你准备","我来做饭","我已经约","我来约","我去问","已记下","记好了","已安排","我帮你约","i’ll join","i'll join","i can ask them","i can go with you","帮你拍","为你拍","帮你拍张照","要不要我帮你拍","我来给你拍","帮你发","我来发邮件","已经帮","已保存","已添加","帮你保存了","已经记下","我会提醒","我已经安排","我会在明天","我会按时","我已设置","我会通知","我已经把","我已帮","给你拍","给你泡","帮你泡","我刚刚查","帮你订","我给你发","我这就去","i've saved","i’ll remind","i'll remind","i have saved","i scheduled","i've added","i set a reminder","i’ll send","i'll send","i’ve added","i’ve saved","<think","<|","作为一个ai","作为ai"]
    static func readable(_ line:String)->String {
        var sentences=[String](),current=""
        for ch in line {
            current.append(ch)
            if "。！？!?\n".contains(ch) || ch=="." && current.count>8 {sentences.append(current);current=""}
        }
        if !current.isEmpty {sentences.append(current)}
        return sentences.enumerated().prefix(while:{ pair in
            let text=pair.element.folded
            if text.hasAny(claims) || text.contains("[local action") {return false}
            if text.match(#"(?:已|都|我帮你|我替你|帮你|已经|给你).{0,18}(?:排进|放进|存入|保存|记到|记进|排到|加进|添加|加入|改到|改成|挪到|移到|顺延).{0,14}(?:了|好啦|好了|完毕)|(?:待办|清单|日程|心愿单|日记)(?:已经|里)?(?:加好|存好|改好|已更新|了)[。！!]"#) != nil{return false}
            return true
        }).map(\.element).joined().clean
    }
}
extension Store {
    func quickConversation(_ raw:String,_ q:String,_ d:inout Dialogue)->Bool{
        let free=q.match(#"(?:如何|怎么做|怎样|为什么|帮我|建议|what should|how do)"#)==nil
        if free && q.hasAny(["没干","没做","没干嘛","什么也没","did nothing"]) && q.hasAny(["累","没电","tired","exhausted"]){
            respond("累又不用拿今天的成果来换。今天就算一件事都没做，也可以累啊。","You don’t have to earn the right to be tired.",d);return true
        }
        if free && q.hasAny(["终于","总算","finally"]) && q.hasAny(["投出去","投了","提交了","交上去","交掉","发出去","sent it","submitted"]){
            let subject=q.hasAny(["简历","申请","投出去"]) ? "投":"发"
            respond("啊啊啊终于\(subject)了！！光是那个「终于」就知道，你等这一刻等多久了。","Finally!! I can hear the relief in that one word.",d);return true
        }
        if free && q.hasAny(["收藏","存了","saved"]) && q.hasAny(["穿搭","outfit"]) && q.hasAny(["照样","还是","又穿","still wear"]){
            if let hit=raw.match(#"(?:那件|那条|那双|我的)([^。！？!，,]{2,10})"#){
                respond("收藏夹里竞争这么激烈，\(hit[1])稳坐首发。","All those contenders and your old favorite still gets picked.",d)
            }else{respond("哈哈哈，收藏夹里的你和早上出门的你，大概一直没见过面。","Morning you and your saved outfits really ought to meet sometime.",d)}
            return true
        }
        if free && q.hasAny(["客气","客套","随口一说"]) && q.hasAny(["下次","约我","一起","真心","认真的"]){
            respond("最挠人的就是这个「下次」。听起来像个约定，又没落到具体哪一天。","That little “next time” can sound like a plan and still leave you guessing.",d);return true
        }
        if let a=raw.match(#"(?:起名|名字|取名|取了个名|取了名字|取了个名字|叫它)[是叫为 ]*([^，。！？!?,\s]{1,12})[，。]"#),
           q.hasAny(["叫什么","什么名","记得名字","记住没"]) {
            respond("\(a[1])。记住啦。","\(a[1]). Got it.",d);return true
        }
        if q.hasAny(["叫什么名字","它叫什么","给它起了什么","我刚说的名字","what did i name","what's its name"]) {
            let mine=book.entries.dropLast().reversed().filter{$0.kind == .chat && $0.mine && !$0.hidden && $0.restricted != true}.prefix(10)
            for m in mine {
                if let a=m.text.match(#"(?:起名叫|名字叫|取名叫|叫它|named (?:it|her|him) )([^，。！？!?,\s]{1,14})"#),!a[1].hasAny(["什么","啥"]) {
                    respond("\(a[1])，你刚才取的。","You called it \(a[1]).",d);return true
                }
            }
        }
        if q.hasAny(["衣柜里有什么","我的衣柜里","衣柜有什么","what's in my wardrobe"]) {
            let list=records(.things).filter{$0.file?.desk=="closet"}
            let names=list.prefix(6).map{$0.text}.joined(separator:en ? ", ":"、")
            respond(list.isEmpty ? "衣柜还是空的。":"有 \(list.count) 件。\n"+names,list.isEmpty ? "Your wardrobe is empty.":"\(list.count) pieces.\n"+names,d);return true
        }
        if q.hasAny(["穿了几次","穿过几次","每次穿","cost per wear","how many times have i worn"]) {
            let hits=records(.things).filter{$0.file?.desk=="closet" && (q.contains($0.text.folded) || $0.id==d.source)}
            if hits.count==1,let m=hits.first {
                let count=m.file?.wears?.count ?? 0
                let price=count==0 ? "":m.cents.map{"¥"+money($0/count)} ?? ""
                let msg=price.isEmpty ? "":tr("平均每次 \(price)。"," \(price) per wear.")
                respond("「\(m.text)」记过 \(count) 次。"+msg,"\(m.text), \(count) wears."+msg,d,reference:m.id);return true
            }
        }
        if q.hasAny(["想认识谁","我还想认识","想认识哪些","who do i want to meet"]){
            let names=records(.people).filter{($0.file?.desk=="want" || $0.file?.intro==true && $0.visitState != .met) && !$0.done}.map{$0.person}.joined(separator:en ? ", ":"、")
            respond(names.isEmpty ? "这里还没记过人。":names,names.isEmpty ? "No one on that list yet.":names,d);return true
        }
        if let v=raw.match(#"^(.{1,12}?)认识谁[呀啊呢？?]*$"#){
            let n=canon(v[1])
            let friends=connections(n).joined(separator:en ? ", ":"、")
            respond(friends.isEmpty ? "还没给 \(n) 连过线。":friends,friends.isEmpty ? "No connections recorded for \(n).":friends,d);return true
        }
        if q.hasAny(["上次","想买","又看","记得","之前","last time","buy","remember"]){
            let notes=records(.pages).filter{$0.file?.desk=="lesson" && !$0.confidential && !$0.hidden}
            if let hit=notes.first(where:{note in
                let keys=(note.file?.tag ?? "").components(separatedBy:CharacterSet(charactersIn:"，, 、#"))
                return keys.contains{$0.count>=2 && q.contains($0.folded)}
            }){
                d.source=hit.id
                respond("你上回给自己留过一句话。\n「\(hit.text)」","You left yourself this note.\n“\(hit.text)”",d,buttons:["read"],reference:hit.id);return true
            }
        }
        return false
    }
    func fitted(_ degrees:Int,_ variation:Int)->String? {
        let clothes=records(.things).filter{$0.file?.desk=="closet" && $0.restricted != true}
        func piece(_ keys:[String])->String? {
            let pool=clothes.filter{($0.text+" "+($0.file?.tag ?? "")).folded.hasAny(keys)}
            if pool.isEmpty{return nil}
            return pool[variation % pool.count].text
        }
        let base=piece(degrees<12 ? ["打底衫","毛衣","高领","羊毛衫","sweater","knit","turtleneck"]:degrees<21 ? ["长袖","衬衫","薄毛衣","卫衣","shirt","sweatshirt"]:["短袖","t恤","白t","白 t","背心","tee","t-shirt","tank"])
        let lower=piece(degrees<16 ? ["长裤","牛仔裤","直筒裤","jeans","trousers"]:["半身裙","长裙","短裤","牛仔裤","skirt","shorts","jeans"])
        let coat=piece(degrees<5 ? ["羽绒","puffer"]:degrees<12 ? ["大衣","厚外套","羽绒","coat","puffer"]:["开衫","外套","风衣","cardigan","jacket","trench"])
        guard let base,let lower,degrees>=17 || coat != nil else{return nil}
        let list=[base,lower,degrees<17 ? coat:nil].compactMap{$0}
        guard Set(list).count==list.count else{return nil}
        return list.joined(separator:en ? ", ":"、")
    }
}
