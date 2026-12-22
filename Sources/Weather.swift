import SwiftUI

struct City:Codable,Equatable {
    let name:String
    let latitude:Double
    let longitude:Double
    init(_ name:String,_ lat:Double,_ lon:Double){self.name=name;latitude=lat;longitude=lon}
    static func inText(_ text:String)->City? {
        let pool:[(String,String,Double,Double)]=[
            ("北京","Beijing",39.90,116.40),("上海","Shanghai",31.23,121.47),("杭州","Hangzhou",30.27,120.15),
            ("深圳","Shenzhen",22.54,114.06),("广州","Guangzhou",23.13,113.26),("南京","Nanjing",32.06,118.80),
            ("成都","Chengdu",30.57,104.07),("重庆","Chongqing",29.56,106.55),("武汉","Wuhan",30.59,114.30),
            ("苏州","Suzhou",31.30,120.58),("西安","Xi'an",34.34,108.94),("厦门","Xiamen",24.48,118.09),
            ("天津","Tianjin",39.12,117.20),("长沙","Changsha",28.23,112.94),("香港","Hong Kong",22.32,114.17),
            ("台北","Taipei",25.03,121.57),("新加坡","Singapore",1.35,103.82),("东京","Tokyo",35.68,139.69),
            ("首尔","Seoul",37.57,126.98),("纽约","New York",40.71,-74.01),("伦敦","London",51.51,-0.13),
            ("波士顿","Boston",42.36,-71.06),("洛杉矶","Los Angeles",34.05,-118.24),("旧金山","San Francisco",37.77,-122.42),
            ("悉尼","Sydney",-33.87,151.21),("巴黎","Paris",48.86,2.35),("多伦多","Toronto",43.65,-79.38)]
        for (cn,en,y,x) in pool {
            if text.contains(cn){return City(cn,y,x)}
            if text.folded.contains(en.folded){return City(en,y,x)}
        }
        return nil
    }
}
struct Weather:Codable,Equatable {
    var city:City?
    var fetched=Date()
    var date:String
    var temp:Int
    var feels:Int
    var low:Int
    var high:Int
    var rain:Int?
    var offset:Int
    var clock:String
    func report(_ en:Bool)->String {
        guard let c=city else{return "\(temp)°C"}
        let range="\(low)–\(high)°C"
        let suffix=rain.map{en ? " Chance of rain \($0)%.":"降水概率 \($0)%。"} ?? ""
        if offset==0 {
            return (en ? "\(c.name) at \(clock), \(temp)°C. Feels like \(feels)°C. Today \(range).":"\(c.name) \(clock) 的气温是 \(temp)°C，体感 \(feels)°C。今天 \(range)。")+suffix
        }
        let when=(en ? ["Today","Tomorrow","Day after tomorrow"]:["今天","明天","后天"])[min(2,max(0,offset))]
        return (en ? "\(c.name) \(when.lowercased()) \(range).":"\(c.name)\(when) \(range)。")+suffix
    }
    private struct Envelope:Decodable {
        struct Live:Decodable { let temperature_2m:Double;let apparent_temperature:Double;let time:String }
        struct Days:Decodable {let temperature_2m_min:[Double];let temperature_2m_max:[Double];let precipitation_probability_max:[Int?];let time:[String]}
        var current:Live
        var daily:Days
    }
    static func parse(_ data:Data,_ city:City,_ n:Int)throws->Weather {
        let f=try JSONDecoder().decode(Envelope.self,from:data)
        let d=f.daily
        guard d.time.indices.contains(n),d.temperature_2m_min.indices.contains(n),d.temperature_2m_max.indices.contains(n) else {throw URLError(.cannotParseResponse)}
        let low=Int(d.temperature_2m_min[n].rounded()),high=Int(d.temperature_2m_max[n].rounded())
        let middle=(low+high)/2
        return Weather(city:city,date:d.time[n],temp:n==0 ? Int(f.current.temperature_2m.rounded()):middle,feels:n==0 ? Int(f.current.apparent_temperature.rounded()):middle,low:low,high:high,rain:d.precipitation_probability_max.indices.contains(n) ? d.precipitation_probability_max[n]:nil,offset:n,clock:String(f.current.time.suffix(5)))
    }
    static func get(_ base:String,_ values:[String:String])async throws->Data {
        var u=URLComponents(string:base)!
        u.queryItems=values.map{URLQueryItem(name:$0.key,value:$0.value)}
        var request=URLRequest(url:u.url!,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:10)
        request.setValue("Life/0.3 private iOS weather",forHTTPHeaderField:"User-Agent")
        let (data,response)=try await URLSession.shared.data(for:request)
        guard (response as? HTTPURLResponse)?.statusCode==200 else{throw URLError(.badServerResponse)}
        return data
    }
    static func locate(_ text:String,en:Bool)async throws->City {
        struct Results:Decodable {
            struct Place:Decodable {var name:String;var latitude:Double;var longitude:Double;var admin1:String?}
            var results:[Place]?
        }
        let data=try await get("https://geocoding-api.open-meteo.com/v1/search",["name":text,"count":"1","language":en ? "en":"zh"])
        guard let result=try JSONDecoder().decode(Results.self,from:data).results?.first else {throw URLError(.cannotFindHost)}
        return City(result.name,result.latitude,result.longitude)
    }
    static func fetch(_ c:City,_ n:Int)async throws->Weather {
        let d=try await get("https://api.open-meteo.com/v1/forecast",["latitude":String(c.latitude),"longitude":String(c.longitude),"current":"temperature_2m,apparent_temperature","daily":"temperature_2m_max,temperature_2m_min,precipitation_probability_max","forecast_days":"3","timezone":"auto"])
        return try parse(d,c,n)
    }
}

extension Store {
    func clothing(_ w:Weather,_ d:Dialogue,variation:Int=0){
        var next=d;next.topic="outfit";next.weather=w;next.option=variation;next.source=nil
        let t=w.feels-(book.cold == true ? 4:0)
        let cn:[[String]]=[
            ["高领毛衣、长羽绒服、加绒直筒裤和短靴","保暖内搭、厚针织开衫、羽绒外套和灯芯绒裤"],
            ["羊毛衫、深色大衣、直筒牛仔裤和短靴","打底衫、短款羽绒服、阔腿裤和运动鞋"],
            ["白衬衫、针织开衫、长风衣和直筒裤","薄毛衣、牛仔外套、长裤和乐福鞋"],
            ["白 T、薄外套、深蓝牛仔裤和帆布鞋","条纹衬衫、宽松长裤和乐福鞋"],
            ["薄棉短袖、亚麻长裤和低帮鞋","浅色背心、宽松衬衫和短裤"]
        ]
        let eng=[
            ["a turtleneck, long puffer, lined trousers and boots","thermal layers, a heavy cardigan, a puffer and cords"],
            ["a wool sweater, dark coat, jeans and boots","a base layer, short puffer, wide trousers and sneakers"],
            ["a white shirt, cardigan, trench and straight trousers","a light sweater, denim jacket, trousers and loafers"],
            ["a white tee, light jacket, jeans and canvas shoes","a striped shirt, loose trousers and loafers"],
            ["a cotton tee, linen trousers and low tops","a tank, loose shirt and shorts"]
        ]
        let index=t<3 ? 0:t<10 ? 1:t<17 ? 2:t<24 ? 3:4
        let previous=book.entries.reversed().first{m in m.kind == .outfit && m.temperature.map{abs($0-w.feels)<3}==true}
        let reuse=previous != nil && variation%3==0 && book.cold != true
        let slot=variation%2
        let own=variation%2==0 ? fitted(t,variation/2):nil
        let outfit=own ?? (reuse ? previous!.display(en):(en ? eng[index][slot]:cn[index][slot]))
        next.outfit=outfit
        let rain=(w.rain ?? 0)>=50
        let suffix=rain ? tr("降水概率有 \(w.rain ?? 0)%，鞋子换成防水的，带伞。","Rain is likely. Bring an umbrella and waterproof shoes."):w.high-w.low>=9 ? tr("早晚温差大，外层选能随手脱的。","Pick a removable layer for the temperature swing."):""
        let lead=own != nil ? tr("从你衣柜里挑了这套。","From your wardrobe, "):reuse ? tr("上回温度差不多，你存过这套。","You saved this in similar weather."):tr("我会选","I’d pick ")
        let line=lead+outfit+(en ? ". ":"。")+suffix
        let weather=w.city==nil ? "":w.report(en)+"\n\n"
        respond(weather+line,weather+line,next,buttons:["saveFit","otherFit","cold"])
    }
    func weatherRequest(_ raw:String,_ q:String,_ action:String?,_ state:Dialogue)->Bool {
        var d=state
        let ask=q.hasAny(["气温","温度","几度","多少度","天气","下雨吗","下雨么","会下雨","带伞","冷不冷","热不热","weather","temperature","how cold","how hot","rain today"])
        let clothes=q.hasAny(["穿什么","穿啥","怎么穿","穿哪件","穿衣建议","搭配建议","穿搭建议","穿哪套","what to wear","what should i wear","suggest an outfit"])
        let same=["weather","outfit","city"].contains(d.topic)
        if action=="saveFit" || q.hasAny(["就存这套","保存这套","就穿这个","就穿这套","存下这套","存这套","save this outfit"]) {
            guard let outfit=d.outfit else {respond("想存哪一套？把单品写给我就行。","Which pieces should I save?",d);return true}
            storeFit(outfit,d);return true
        }
        if let line=raw.match(#"^(?:帮我)?(?:存一套穿搭|存穿搭|记录穿搭|存一套|记一下穿搭|保存穿搭|记穿搭|存outfit|save outfit|save an outfit)\s*[:：]?\s*(.+)$"#)?[1] {
            storeFit(line,d);return true
        }
        if action=="cold" || q.hasAny(["我怕冷","比较怕冷","我不怕冷","i get cold easily"]) {
            book.cold = !q.hasAny(["不怕冷"])
            if let w=d.weather {clothing(w,d)}
            else {respond(book.cold==true ? "记住了，搭衣服时会多留一层。":"好，按正常体感来。","Got it. I’ll remember that when suggesting layers.",d)}
            return true
        }
        if let w=d.weather,action=="otherFit" || (d.topic=="outfit" && q.hasAny(["换一套","换一身","换个","another outfit"])) {
            clothing(w,d,variation:(d.option ?? 0)+1);return true
        }
        if clothes,let part=q.match(#"(-?[0-9]{1,2})\s*(?:度|°|℃)"#),let n=Int(part[1]) {
            clothing(Weather(date:"",temp:n,feels:n,low:n,high:n,offset:0,clock:""),d);return true
        }
        let next=same && ["明天呢","那明天呢","后天呢","今天呢","tomorrow","那今天呢"].contains(q)
        let inCity=City.inText(raw)
        let cityAnswer=d.topic=="city" && action==nil && (inCity != nil || raw.match(#"^[a-zA-Z .'-]{2,35}$|^[\p{Han}]{2,8}$"#) != nil)
        guard ask || clothes || action=="fit" || next || cityAnswer || action=="retryWeather" || (same && inCity != nil && q.hasSuffix("呢")) else{return false}
        if q.hasAny(["取消","算了","不知道","不用了"]) {d.topic="";respond("好。","Okay.",d);return true}
        var offset=q.hasAny(["后天","day after tomorrow"]) ? 2:q.hasAny(["明天","tomorrow","明早"]) ? 1:0
        let dress=clothes || action=="fit" || ((cityAnswer || next || action=="retryWeather") && d.query=="fit")
        if cityAnswer || action=="retryWeather" {offset=d.option ?? 0}
        if dress && !q.hasAny(["今天","明天","后天","today","tomorrow"]),inCity==nil,same,let w=d.weather {
            if w.city==nil {clothing(w,d);return true}
            offset=w.offset
        }
        if !same {d.weather=nil;d.outfit=nil}
        if !clothes && action != "fit" {d.outfit=nil}
        d.topic="weather";d.query=dress ? "fit":"temp";d.option=offset;d.source=nil
        let city=inCity ?? book.city
        var custom=cityAnswer && inCity == nil ? raw.dropPattern("^(我在|我住在|在)"):""
        if inCity==nil,let explicit=raw.match(#"^([\p{Han}]{2,6}?)(?:的)?(?:今天天气|明天天气|天气|今天几度|气温|温度)"#)?[1],!["今天","现在","明天","这里","当地","体感","室外","外面","现在的","这边"].contains(explicit) {
            custom=explicit
        }
        if !custom.isEmpty && action != "retryWeather" && !["请问","查询","室内","你那","这儿","这边","今天的","今天多少度","今天室外"].contains(custom) {
            d.topic="city"
            respond("我没认出这个地名。把城市名填在这里，查天气时就用它。","I didn’t recognize the city. Enter it here to look it up.",d,buttons:["retryWeather"])
            cityDraft=custom
            panel = .city
            return true
        }
        if city==nil && custom.isEmpty {
            d.topic="city";respond("你在哪个城市？","Which city are you in?",d);return true
        }
        if let w=book.forecast,city==w.city,w.offset==offset,Date().timeIntervalSince(w.fetched)<900,sameDay(w.fetched,Date()) {
            showForecast(w,d,dress);return true
        }
        guard let city else {return false}
        let code=d.lastMessage
        thread=d;waitingFor=code
        Task {
            do {
                let target=city
                let w=try await Weather.fetch(target,offset)
                guard waitingFor==code else{return}
                waitingFor=nil;book.city=target;book.forecast=w
                showForecast(w,d,dress)
            } catch {
                guard waitingFor==code else{return}
                waitingFor=nil
                book.city=city
                respond("暂时没查到天气。你也可以直接告诉我几度，我帮你搭。","Weather is unavailable. Tell me the temperature and I can still suggest an outfit.",d,buttons:["retryWeather"])
            }
        }
        return true
    }
    func showForecast(_ w:Weather,_ state:Dialogue,_ dress:Bool){
        var d=state;d.weather=w;d.outfit=nil
        if dress {clothing(w,d)}
        else {respond(w.report(false),w.report(true),d,buttons:["fit","tomorrow"])}
    }
    func storeFit(_ line:String,_ initial:Dialogue){
        var d=initial
        let w=d.weather
        let match=book.entries.last{$0.kind == .outfit && $0.text==line && sameDay($0.date,now)}
        let e=match ?? Item(kind:.outfit,text:line,mine:true,temperature:w?.feels,cityName:w?.city?.name)
        if match==nil {add(e);d.undo=Correction(original:nil,saved:e)}
        d.source=e.id;d.scope = .outfit
        respond(match==nil ? "收进穿搭簿了。":"这套已经在穿搭簿里了。",match==nil ? "Saved to Outfits.":"Already in Outfits.",d,buttons:match==nil ? ["read","undo"]:["read"],reference:e.id,filed:match==nil ? [e.id]:[])
    }
}
