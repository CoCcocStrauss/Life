import Foundation

extension AtlasWindow {
    static func parse(_ text:String,now:Date)->AtlasWindow? {
        let c=Calendar.current
        if text.hasAny(["所有时间","全部时间","不限时间","一直以来","有史以来","all time","ever recorded"]){return .all}
        if text.hasAny(["前天","昨天","yesterday"]){return .priorDay(text.contains("前天") ? 2:1)}
        if let span=text.match(#"((?:20\d{2}[年/-])?\d{1,2}(?:月|[/-])(?:\d{1,2}[号日]?)?)\s*(?:到|至|to|~|～|–)\s*((?:20\d{2}[年/-])?\d{1,2}(?:月|[/-])(?:\d{1,2}[号日]?)?)"#),
            let a=parse(span[1],now:now),let b=parse(span[2],now:now) {
            let start=a.range(now).lowerBound,end=dayStart(b.range(now).upperBound)
            if end>=start{return .between(start,end)}
        }
        if text.hasAny(["上半年","下半年","first half","second half"]){
            let y=c.component(.year,from:now)-(text.hasAny(["去年","last year"]) ? 1:0)
            let start=c.date(from:DateComponents(year:y,month:text.hasAny(["上半年","first half"]) ? 1:7,day:1))!
            return .between(start,shiftDay(c.date(byAdding:.month,value:6,to:start)!,-1))
        }
        if text.hasAny(["半年","half a year","half year","six months","half-year"]){return .months(6)}
        if let match=text.match(#"(?:过去|最近|近|这|前|过去的|last |past |previous |over )?\s*(\d{1,3}|一|两|二|三|四|五|六|七|八|九|十|十二|two|three|four|five|seven|twelve|thirty)\s*个?\s*(days?|months?|weeks?|years?|天|周|星期|月(?!\d|份)|年)"#){
            let numbers=["一":1,"两":2,"二":2,"三":3,"四":4,"五":5,"六":6,"七":7,"八":8,"九":9,"十":10,"十二":12,"two":2,"three":3,"four":4,"five":5,"seven":7,"twelve":12,"thirty":30]
            if let n=Int(match[1]) ?? numbers[match[1]],n>0 {
                let unit=match[2]
                if unit=="天" || unit.contains("day"){return .days(n)}
                if unit.hasAny(["周","星期","week"]){return .days(n*7)}
                if unit=="年" || unit.contains("year") {
                    if n<100{return .months(n*12)}
                }else if match[0].hasAny(["个","过去","近","这","month","前"]){return .months(n)}
            }
        }
        if let m=text.match(#"(?:(20\d\d)[年/-])?(1[0-2]|0?[1-9])(?:月|[/-])([0-3]?\d)?(?:号|日)?"#){
            let year=Int(m[1]) ?? (c.component(.year,from:now)-(text.contains("去年") ? 1:0))
            let month=Int(m[2])!
            let day=Int(m[3]) ?? 1
            if let d=c.date(from:DateComponents(year:year,month:month,day:day)),c.component(.day,from:d)==day{
                return .between(d,m[3].isEmpty ? shiftDay(c.date(byAdding:.month,value:1,to:d)!,-1):d)
            }
        }
        if let m=text.match(#"(?<!\d)(20\d\d)(?:年|\b)"#),let year=Int(m[1]),let d=c.date(from:DateComponents(year:year,month:1,day:1)){
            return .between(d,shiftDay(c.date(byAdding:.year,value:1,to:d)!,-1))
        }
        let periods:[(AtlasWindow,[String])]=[
            (.days(1),["今天","今日","today"]),(.week(-1),["上周","上星期","上个星期","last week","previous week"]),
            (.week(0),["这周","本周","这个星期","this week"]),(.month(-1),["上个月","上月","last month","previous month"]),
            (.month(0),["这个月","本月","这月","this month"]),(.year(-1),["去年","last year"]),
            (.year(0),["今年","本年","this year"]),(.days(7),["最近一周","past week"]),(.months(1),["past month"]),
            (.months(12),["past year"])]
        return periods.first{text.hasAny($0.1)}?.0
    }
}
enum AtlasReading {
    case plan(AtlasPlan), choose([String]), unsupported
}
extension Store {
    func atlasAnswer(_ plan:AtlasPlan,at date:Date?=nil)->AtlasAnswer {
        let index=AtlasIndex(book.entries,now:date ?? now)
        return index.run(plan,scope:atlasScope,en:en,tracks:Dictionary(uniqueKeysWithValues:tracks.map{($0.id,$0.title(en))}))
    }
    func atlasName(_ text:String)->String? {
        let people=atlasPeople
        if text.contains("小林"),people.contains("Lin"),!people.contains("小林"){return "Lin"}
        return people.sorted{$0.count>$1.count}.first{person in
            let p=person.clean.folded
            guard !p.isEmpty,text.contains(p) else{return false}
            if p.first?.isASCII==true {
                return text.match("(?<![a-z0-9])"+NSRegularExpression.escapedPattern(for:p)+"(?![a-z0-9])") != nil
            }
            return p.count>1 || text.hasAny(["跟"+p,"和"+p,"给"+p,"与"+p]) || text==p
        }
    }
    func readAtlas(_ raw:String,previous:AtlasPlan?,chosen:String?=nil,at date:Date?=nil)->AtlasReading {
        let instant=date ?? now
        let v=raw.speech
        guard !v.isEmpty, v.count<=360 else{return .unsupported}
        func any(_ hints:String...)->Bool {v.hasAny(hints)}
        if any("库存","inventory","supplies") && any("损失","价值","值多少钱","loss","lost","worth","value") {
            var p=AtlasPlan(kind:.things,metric:.price)
            p.stockMode=any("损失","丢","lost","loss") ? "losses":"stock"
            if p.stockMode=="losses" {p.window=AtlasWindow.parse(v,now:instant) ?? .all}
            return .plan(p)
        }
        let gap=v.match(#"(\d{1,4}|一|两|二|三|四|五|六|七|八|九|十)\s*(天|个?月|周|days?|months?|weeks?)"#)
        let missing=any("没见","未见","没再见","没碰面","没约过","没跟","没和","没再和","haven't seen","haven’t seen","not seen","longest since","last saw","last met","last seen","多久没","没再碰面")
        if (missing && any("朋友","见","碰面","跟谁","和谁","约过","seen","last met","last saw","longest since")) ||
            (previous?.gapDays != nil && gap != nil && any("只看","以上","超过","呢","over","more than")) {
            var plan=AtlasPlan.meetings
            plan.group = .person
            if let name=chosen ?? atlasName(v),!MeetupWords.unspecified(name){plan.person=name}
            var days=0
            if let g=gap,let n=Moment.number(g[1]){
                let unit=g[2].folded
                if unit.contains("月") || unit.hasPrefix("month") {
                    let back=Calendar.current.date(byAdding:.month,value:-n,to:instant) ?? instant
                    days=Calendar.current.dateComponents([.day],from:dayStart(back),to:dayStart(instant)).day ?? 0
                }else {days=n*(unit=="周" || unit.hasPrefix("week") ? 7:1)}
                if any("超过","more than","over "){days+=1}
            }
            plan.gapDays=days
            return .plan(plan)
        }
        if any("为什么","原因","预测","为什么会","影响","相关性","导致","是不是因为","why ","predict","caused","correlation"," delete ","删除","清空","修改","转账给","比较","对比","比上","compared","compare ","高于","低于","大于","超过","少于","more than","less than","到现在为止的增长"){return .unsupported}
        let window=AtlasWindow.parse(v,now:instant)
        let name=chosen ?? atlasName(v)
        let pronoun=any("她","跟他","和他","与他","这个人","这位","那个人","对方","他呢","他俩","我们","我俩","他们","with him","with her","with them","that person","we ","our ","together","this person","their ","them "," her "," him ")
        let people=any("谁","哪些人","哪位","哪个朋友","每个人","哪个小伙伴","按人","分人","朋友排名","who","by person","by friend","which friend","with whom")
        let meeting=any("见面","见了","见过","见得","碰面","碰头","聚会","约饭","约会","面基","约见","见谁","跟谁玩","和谁玩","找谁玩","出去最多","常约","打交道","碰到","聚得","常和谁","约得最多","常见的朋友","常跟谁","hang out","hung out","meet","saw ","met ","see ","seen ","seeing ","spent time with ","socializ")
        let outing=any("出去","一起","出门","聚餐","出游","出去玩","在一起","吃饭","玩了","outings","going out","when we","go out","went out","out with","together")
        let place=any("哪儿","哪里","地点","去哪","哪家","去了哪","常去","去的地方","地方最多","where","which place","by place","by location","which restaurant")
        let due=any("待收","没还","未还","欠我","没收回","owes","owe me","outstanding","repaid")
        let paid=any("我付","实付","垫付","我出的钱","付出去","实际付","i paid","paid by me","fronted","paid in full")
        let share=any("我承担","我那份","我这份","我自己","自己付","我分摊","我的份","my share","my part")
        let spend=due || paid || share || any("花了","花的","花费","花出去","花销","花过","付了多少","总计花","总共花","共花","花钱","花销","开销","支出","消费","多少钱","花多少","用了多少","花得","花最多","花在","账单","消费额","花掉","钱包瘪","花出去多少","spent","spend","expense","cost us","how much","payments","outlay")
        let mood=any("心情","情绪","心理记录","mood","how did i feel")
        let dayContext=any("那天","当天","同一天","见完","见面后","on days","same day","days i met")
        let isTop=any("最多","最少","最常","最频繁","最经常","第一","最贵","最便宜","most","least","top ","often","highest","lowest","frequent")
        let grouping=any("按月","每个月","分月","每月","逐月","月份","哪个月","哪月","which month","by month","monthly","each month","分类","类别","按类","品类","by category","breakdown","按主线","哪条主线","by track","星期几","周几","day of the week","by weekday")
        let average=any("平均","每笔","均价","average","mean ","per payment")
        let completed=any("完成","做完","做了几件事","划掉","finished","finish","completed","complete","done")
        let exclusion=any("去掉","排除","不算","除去","不含","别算","不包括","excluding","without","exclude","except","leave out")
        let restore=any("加回来","算上","取消排除","包括所有","include again","add back","include travel")
        let category=AtlasIndex.categories.first{words in
            words.contains{word in v.contains(word) && !["吃饭","餐厅","礼物","gift","电影","movie"].contains(word)}
        }?.first
        let filterOnly=any("只看","只算","筛选","只要","仅看","only ","filter ","just ") || exclusion || restore
        let quoted=v.match(#"[「“\"《]([^」”\"》]+)[」”\"》]"#)?[1]
        let identifiedTrack=tracks.first{t in [t.title(false),t.title(true)].contains{!$0.isEmpty && v.contains($0.folded)}}
        let custom=studio.tools.first{w in [w.name,w.alias].contains{!$0.clean.isEmpty && v.contains($0.folded)}}
        let isMoney=spend && !any("收入","赚了","income","earned","单次穿","cost per wear","礼物值","礼物总价")
        let hasRankedVisit=meeting && people && isTop && isMoney && pronoun
        if hasRankedVisit && chosen==nil {
            var rank=AtlasPlan.meetings;rank.window=window ?? previous?.window ?? .all;rank.group = .person
            rank.ascending=any("最少","least")
            let leaders=atlasAnswer(rank,at:instant).leaders
            guard leaders.count==1 else{return .choose(leaders)}
            return readAtlas(raw,previous:rank,chosen:leaders[0],at:instant)
        }
        if name==nil && !people && !pronoun && (meeting || spend || outing || mood) &&
            v.match(#"(?:跟|和|与|with )\s*[^?？,，。]{1,20}(?:出去|出门|一起|见面|见了|见过|吃饭|花了|喝了|碰面|聚会|出去玩|吃了)|\bwith [a-z]+"#) != nil {
            return .choose([])
        }
        let explicitPerson: String?
        let rankIndex=any("第二名","第二个","第二位","second one","runner-up") ? 1:any("第三名","第三个","第三位","third one") ? 2:nil
        if let name {explicitPerson=name}
        else if let i=rankIndex,let prev=previous,prev.group == .person {
            let list=atlasAnswer(prev,at:instant).people
            guard list.indices.contains(i) else{return .choose(list)}
            explicitPerson=list[i]
        } else if pronoun && !people {
            if let prior=previous,!prior.person.isEmpty {explicitPerson=prior.person}
            else if !atlasScope.person.isEmpty{explicitPerson=atlasScope.person}
            else if let prior=previous,prior.group == .person {
                let list=atlasAnswer(prior,at:instant).leaders
                guard list.count==1 else{return .choose(list)}
                explicitPerson=list[0]
            } else {return .choose([])}
        } else {explicitPerson=nil}

        var fresh:AtlasPlan?
        let groupOnly=(filterOnly || grouping || average || place) && !meeting && !spend && !mood && !completed && previous != nil
        if let w=custom {
            let field=w.fields.first{f in [1,6,7,10].contains(f.type) && !f.name.clean.isEmpty && v.contains(f.name.folded)}
            if field==nil && (average || spend || any("总和","合计","sum of")) {return .unsupported}
            fresh=AtlasPlan(kind:.note,metric:field==nil ? .count:.number,project:w.id,field:field?.id,fieldName:field?.name ?? "",projectName:w.name,dateField:w.dateField)
        }else if groupOnly && !(place && previous?.withVisit==true && !grouping) && !any("心情","任务","运动","睡眠","日记","收入","血糖","哮喘","峰流速","缓解药","体重","weight","glucose","peak flow","asthma","reliever","health","task","sleep","mood","exercise","income") {
            fresh=nil
        }else if any("单次穿","穿一次","每次穿","cost per wear","per wear","穿得最多","穿过几次","穿了几次","wears","most worn","哪件衣服"){
            let cost=any("成本","价格","单次穿","多少钱","cost","price")
            fresh=AtlasPlan(kind:.things,desk:"closet",metric:cost ? .perWear:.wears,group:.entry,ascending:cost)
        }else if any("收入","赚了","income","earned"){
            fresh=AtlasPlan(kind:.finance,desk:"income",metric:.price)
        }else if any("哮喘","峰流速","缓解药","asthma","peak flow","reliever") || (previous?.desk=="asthma" && any("夜醒","无症状","有症状","活动受限","waking","symptoms")){
            if any("风险","严重","建议","该不该","是否","该用","怎么办","risk","should","advice","severity"){return .unsupported}
            fresh=AtlasPlan(kind:.care,desk:"asthma")
            if any("峰流速","peak flow"){
                fresh?.asthmaFilter="flow";fresh?.metric = .number
            }else if any("缓解药","reliever"){
                fresh?.asthmaFilter="uses";fresh?.metric = .number
            }else if any("夜醒","夜间醒","晚上醒","waking","woke"){fresh?.asthmaFilter="waking"}
            else if any("无症状","没有症状","没症状","no symptoms","symptom-free"){fresh?.asthmaFilter="clear"}
            else if any("有症状","有几天发作","with symptoms"){fresh?.asthmaFilter="symptoms"}
            else if any("活动受限","activity limited"){fresh?.asthmaFilter="limited"}
        }else if mood {
            fresh=AtlasPlan(kind:.mood)
        }else if any("血糖","体重","指标","体温","血压","glucose","weight","measurements","temperature"){
            fresh=AtlasPlan(kind:.measure,metric:average || isTop ? .measure:.count)
            if let key=["血糖","体重","体温","血压","glucose","weight","temperature"].first(where:v.contains){fresh?.term=key}
        }else if any("日记","journal","diary"){fresh=AtlasPlan(kind:.journal)}
        else if any("专注","focus"){fresh=AtlasPlan(kind:.focus,metric:any("几次","次数","how many times","sessions") ? .count:.minutes)}
        else if any("运动","健身","workout","exercise") && !(dayContext && any("睡眠","sleep","专注","focus")){fresh=AtlasPlan(kind:.care,desk:"activity")}
        else if any("睡眠","睡了","sleep"){fresh=AtlasPlan(kind:.care,desk:"sleep")}
        else if any("书籍","读了","看书","本书","读过","books","reading"){fresh=AtlasPlan(kind:.note,desk:"reading")}
        else if any("看过","看了","电影","movies","films") && !spend && !filterOnly {fresh=AtlasPlan(kind:.note,desk:"film")}
        else if any("音乐","听过","专辑","music","albums"){fresh=AtlasPlan(kind:.note,desk:"music")}
        else if any("收藏","收藏夹","bookmark","saved posts","clips"){fresh=AtlasPlan(kind:.clips)}
        else if any("心愿","愿望","wish"){fresh=AtlasPlan(kind:.wish);if any("实现","fulfilled","realized"){fresh?.status=true}}
        else if any("礼物","送过","送了","送给","礼品","gift","present") && !filterOnly && !isMoney {
            fresh=AtlasPlan(kind:.gift,metric:any("总价","礼物值","value") ? .price:.count)
            if any("收到","送我","received"){fresh?.incoming=true}
            else if any("送给","送了","送过","sent","gave"){fresh?.incoming=false}
        }else if isMoney || any("饭钱","餐饮","花了几笔","消费记录") && !filterOnly {
            fresh=AtlasPlan(kind:.expense,metric:due ? .due:paid ? .paid:any("几笔","多少笔","how many") ? .count:.share)
        }else if any("待办","任务","tasks","to-do","todos") || completed && !meeting {
            fresh=AtlasPlan(kind:.task)
            if any("未完成","没做完","没完成","还没","未做","unfinished","open ","pending","incomplete"){fresh?.status=false}
            else if completed {fresh?.status=true}
        }else if meeting || (place && (previous==nil || previous?.withVisit==true)) || outing && previous==nil {
            fresh = .meetings
        }else if any("认识","新朋友","contacts","friends added"){fresh=AtlasPlan(kind:.people,desk:"profile")}
        else if any("穿搭","搭配","outfit"){fresh=AtlasPlan(kind:.outfit)}
        else if any("申请","application"){fresh=AtlasPlan(kind:.application)}
        else if any("就医","看病","doctor"){fresh=AtlasPlan(kind:.care,desk:"doctor")}
        else if any("服药","用药","吃药","medicine"){fresh=AtlasPlan(kind:.care,desk:"medicine")}
        else if any("身体感受","症状","symptom"){fresh=AtlasPlan(kind:.care,desk:"symptom")}
        else if any("餐厅","探店","places visited"){fresh=AtlasPlan(kind:.places)}
        else if previous==nil || !(filterOnly || grouping || window != nil || explicitPerson != nil || average || place || category != nil || identifiedTrack != nil || quoted != nil || people || any("明细","记录呢","一共呢","合计","总共","details","total","break down","全部人物","所有人","所有类别","everyone")) {return .unsupported}
        guard var q=fresh ?? previous else{return .unsupported}
        let sameSource = previous?.kind==q.kind && previous?.desk==q.desk && previous?.project==q.project
        let contextual=pronoun || explicitPerson != nil || any("那","呢","再","接着","其中","换成","what about","how about","and ","instead","of those") || fresh==nil || paid || due || share || hasRankedVisit
        if let prior=previous,sameSource && contextual {
            q=prior
            if let f=fresh {
                if f.kind == .expense {q.metric=f.metric}
                if let status=f.status{q.status=status}
                if let incoming=f.incoming{q.incoming=incoming}
                if !f.term.isEmpty{q.term=f.term}
            }
        }
        q.window=window ?? (contextual || sameSource ? previous?.window:nil) ?? .all
        if contextual,let prev=previous {
            q.person=prev.person
            if let track=prev.track{q.track=track}
            if q.withVisit || prev.withVisit || prev.visits {q.excluded=prev.excluded}
        }
        if let who=explicitPerson {q.person=who;if q.group == .person {q.group=nil}}
        if let t=identifiedTrack {q.track=t.id}
        if let f=fresh,f.desk=="asthma"{
            q.asthmaFilter=f.asthmaFilter;q.metric=f.metric;q.average=false
            if q.asthmaFilter=="flow" && !isTop{q.average=true}
        }
        if q.kind == .measure{
            for (category,words) in ReadingLexicon.phases where v.hasAny(words) {q.mealContext=category}
            if any("after meals"){q.mealContext="after"}
            if any("全部读数","all readings"){q.mealContext=nil}
        }
        if q.desk?.isMedia==true{
            if any("收藏","favorite","bookmarked"){q.savedWork=true}
            if any("看过","读过","听过","finished","watched"){q.status=true}
            if let a=v.match(#"([一二三四五1-5])\s*(?:星|stars?)"#),let idx=["一","二","三","四","五","1","2","3","4","5"].firstIndex(of:a[1]){q.ratedStars=idx%5+1}
        }
        if any("所有人","全部人物","everyone","不限人物"){q.person=""}
        if let term=quoted{q.term=term}
        if exclusion {
            guard let key=quoted ?? category ?? ["餐厅","吃饭","礼物","电影","咖啡","旅游","出差","gift","coffee"].first(where:v.contains) else{return .unsupported}
            q.excluded=key
            if q.term==key{q.term=""}
        }else if restore {
            q.excluded=""
        }else if q.kind == .expense || q.visits {
            if any("餐饮","吃饭","饭钱","food","dining","restaurant","dinner","lunch") {q.term="餐饮"}
            else if let category {q.term=category}
            if any("只看咖啡","只算咖啡","咖啡花","coffee only","on coffee"){q.term="咖啡"}
        }
        if any("所有类别","全部开销","全部支出","all categories","all expenses","所有花销"){q.term="";q.excluded=""}
        if q.kind == .expense && !exclusion && !restore {
            if any("买书","书费","on books"){q.term=v.contains("books") ? "books":"书"}
            if any("礼物","买礼物","gifts"){q.term="礼物"}
            if any("咖啡","coffee"){q.term=v.contains("coffee") ? "coffee":"咖啡"}
            if let key=v.match(#"(?:买了?|购买|订了?)([\p{Han}]{1,10}?)(?:一共|合计|总共|共|总计)?(?:花了|花费|用了多少)"#)?[1],category==nil {q.term=key}
            if let key=v.match(#"(?:spend|spent|spending) on ([a-z][a-z ]{1,28}?)(?: last | this | over | in | during |$)"#)?[1],category==nil {q.term=key.clean}
        }
        if q.kind == .expense && (meeting || outing && (!q.person.isEmpty || people) || (contextual && (previous?.visits==true || previous?.withVisit==true)) || hasRankedVisit) {q.withVisit=true}
        if q.kind != .expense && !q.visits && (meeting || (dayContext && contextual && (previous?.withVisit==true || previous?.visits==true))) {
            q.withVisit=true;q.sameDayOnly=dayContext
        }
        if q.visits || any("不用关联","所有账目","all payments"){q.withVisit=false;q.sameDayOnly=false}
        if q.withVisit && dayContext{q.sameDayOnly=true}
        if dayContext && !q.withVisit && !q.visits {
            if any("运动","锻炼","健身","workout","exercis") && q.desk != "activity" {q.onDays = "activity"}
            else if any("专注","focus") && q.kind != .focus {q.onDays = "focus"}
            else if meeting {q.withVisit=true;q.sameDayOnly=true}
            else {return .unsupported}
        }
        if q.kind == .mood && any("最好","最差","最开心","最快乐","最低落","最糟","best mood","happiest","worst mood"){return .unsupported}
        if any("每次见面平均","每次见面花","平均每次见","平均一次见面","per meetup"){return .unsupported}
        if q.kind == .expense && q.term.isEmpty && quoted==nil && !exclusion && !filterOnly {
            let tags=Set(book.entries.filter{$0.kind == .expense && !$0.hidden}.map(\.atlasTag)).filter{!$0.isEmpty}
            if let tag=tags.sorted(by:{$0.count>$1.count}).first(where:{$0.count>1 && v.contains($0.folded)}){q.term=tag}
        }
        if q.kind == .expense && any("账单") && !any("花","支出","消费"){return .unsupported}
        if place {q.group = .place}
        else if people && !hasRankedVisit && chosen==nil && !any("认识","新朋友"){q.group = .person;q.person=""}
        else if any("分类","类别","品类","按类","by category","breakdown") && !any("所有类别"){q.group = .category}
        else if any("每个月","分月","每月","按月","逐月","月份","哪个月","哪月","which month","by month","monthly","each month"){q.group = .month}
        else if any("星期几","周几","day of the week","by weekday"){q.group = .weekday}
        else if any("按主线","哪条主线","by track"){q.group = .track}
        else if any("合计","总共","一共呢","total","不分","明细","details"){q.group=nil}
        else if isTop && q.group==nil && q.visits && q.person.isEmpty {q.group = .person}
        else if isTop && q.group==nil && q.metric != .count && !hasRankedVisit {q.group = .entry}
        if average && q.metric == .count {return .unsupported}
        if average{q.average=true}
        if any("合计","总共","一共","total","sum "){q.average=false}
        if q.asthmaFilter=="flow" && !isTop{q.average=true}
        if any("最少","最低","最小","最便宜","least","lowest","cheapest"){q.ascending=true}
        if any("最多","最高","最贵","most","highest"){q.ascending=false}
        if q.kind != .focus && any("几小时","几分钟","多久","时长","多久一次","hours","minutes","how long","per outing","人均","每次出去平均","次数占比","比例","百分比"){return .unsupported}
        return .plan(q)
    }
}
