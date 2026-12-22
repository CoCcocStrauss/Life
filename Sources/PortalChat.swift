import Foundation

extension Store {
    // Accept explicit diary fragments. Never infer a medical cause from symptoms.
    func portalIntake(_ text:String,dialogue d:Dialogue)->Bool {
        let q=text.clean.lowercased()
        guard !q.hasAny(["?","？","怎么办","吗","要不要","别记","假如","如果","比如","昨天","明天","不确定","可能","maybe","yesterday","tomorrow"]) else{return false}
        if let a=text.match(#"^(?:我|今天|我今天)?(?:记账[：: ]*)?(?:买了?|购买了?|购入|补货|bought )(.{1,36}?)[，, ]*(?:花了|共|一共|花费|用了|付了|for )?[¥￥ ]*(\d{1,7}(?:\.\d{1,2})?)\s*(?:元|块钱|块)?[。！!]*$"#),
           SupplyLot.parse(a[1]) != nil,let amount=validPrice(a[2]),amount>0 {
            let row=Item(kind:.expense,text:a[1].clean,date:now,mine:true,cents:amount,file:Detail(desk:"expense",tag:tr("购物","Shopping")),restricted:true)
            saveFromChat(row,d,ask:true);return true
        }
        if let a=q.match(#"^(?:记一下|记录|记下|帮我记一下|log )?(?:今天|今日)?(?:哮喘|asthma)[：:，, ]*(.+?)[。!！.]*$"#) {
            var draft=breathDay(now)?.breathing ?? BreathLog()
            let values=["咳嗽":0,"喘鸣":1,"胸闷":2,"气短":3,"cough":0,"wheeze":1,"chest tightness":2,"breathless":3]
            let tokens=a[1].components(separatedBy:CharacterSet(charactersIn:"，,、；;")).map{$0.clean}
            var positive=false,negative=false
            for token in tokens{
                if let i=values[token]{
                    positive=true;draft.clear=false
                    if !draft.symptoms.contains(i){draft.symptoms.append(i)}
                }else if ["无症状","没症状","白天无症状","今天无症状","no symptoms"].contains(token){
                    negative=true;draft.clear=true;draft.symptoms=[]
                }else if ["夜醒","昨晚夜醒","woke up"].contains(token){draft.night=true}
                else if ["没有夜醒","未夜醒","no waking"].contains(token){draft.night=false}
                else if ["活动受限","activity limited"].contains(token){draft.limited=true}
                else if ["活动未受限","activity unaffected"].contains(token){draft.limited=false}
                else if let v=token.match(#"^(?:缓解药|缓解药用了|reliever)\s*(\d{1,3})\s*(?:次|uses?)?$"#){draft.uses=Int(v[1])}
                else if let v=token.match(#"^(?:峰流速|peak flow)\s*(\d{1,5})(?:\s*l/min)?$"#),let flow=Int(v[1]),flow>0{draft.flow=flow}
                else{return false}
            }
            guard !(positive && negative),let entry=breathEntry(draft,now) else{return false}
            saveFromChat(entry,d,ask:true);return true
        }
        if let a=q.match(#"^(?:记一下|记录|记下|log )?(?:心理|身体感受|mind|sensations)[：:，, ]*(.+?)[。!！.]*$"#){
            var mood=MoodLog()
            let feelings=MoodLog.words(false)+MoodLog.words(true).map{$0.lowercased()}
            let tags=MoodLog.names(false)+MoodLog.names(true).map{$0.lowercased()}
            for part in a[1].components(separatedBy:CharacterSet(charactersIn:"，,、；; ")).filter({!$0.isEmpty}) {
                if let idx=feelings.firstIndex(of:part){mood.point=idx%25}
                else if let idx=tags.firstIndex(of:part){if !mood.sensations.contains(idx%6){mood.sensations.append(idx%6)}}
                else if let idx=["轻","中","重","mild","moderate","strong"].firstIndex(of:part){mood.intensity=1+idx%3}
                else{return false}
            }
            guard let m=mindEntry(mood) else{return false}
            saveFromChat(m,d,ask:true);return true
        }
        if let a=text.match(#"^(?:我)?(想读|在读|读完了?|想看|在看|看完了?|看过|想听|在听|听完了?|听过)《([^》]{1,80})》(?:[，, ]*(?:给|打)?([一二三四五1-5])星)?(?:[，, ]+(.+))?[。！!]*$"#){
            let key=a[1].contains("读") ? "reading":a[1].contains("看") ? "film":"music"
            let existing=book.entries.first{$0.file?.desk==key && $0.text.folded==a[2].folded}
            var row=existing ?? Item(kind:.note,text:a[2],date:now,mine:true,file:Detail(desk:key))
            if row.workInfo.status==2 && !a[1].hasPrefix("想"){row=row.replay(at:now)}
            var r=row.workInfo
            r.status=a[1].hasPrefix("想") ? 0:a[1].hasPrefix("在") ? 1:2
            if let star=["一","二","三","四","五","1","2","3","4","5"].firstIndex(of:a[3]){r.stars=star%5+1}
            if !a[4].clean.isEmpty {row.file?.note=a[4].clean}
            row.review=r;row.done=r.status==2;row.completed=row.done ? (row.completed ?? now):nil
            saveFromChat(row,d,ask:true);return true
        }
        return false
    }
}
