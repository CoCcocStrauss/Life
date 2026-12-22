import Foundation
import Security

// Keys are local to the app and space. The test build never reads an existing key.
enum MasterKey {
    enum Service:String {case deepseek,tavily}
    static func attributes(_ privateSpace:Bool,_ service:Service = .deepseek)->[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:(Bundle.main.bundleIdentifier ?? "LifeLab")+"."+service.rawValue,
         kSecAttrAccount as String:privateSpace ? "personal":"sample",
         kSecAttrSynchronizable as String:false]
    }
    static func read(_ space:Bool,service:Service = .deepseek)throws->String {
        var q=attributes(space,service)
        q[kSecReturnData as String]=true
        q[kSecMatchLimit as String]=kSecMatchLimitOne
        var result:CFTypeRef?
        let status=SecItemCopyMatching(q as CFDictionary,&result)
        guard status==errSecSuccess,let data=result as? Data,let key=String(data:data,encoding:.utf8),!key.isEmpty
        else{throw status==errSecItemNotFound ? MasterFailure.key : .vault}
        return key
    }
    static func commit(_ key:String?,space:Bool,service:Service = .deepseek)throws {
        var q=attributes(space,service)
        guard let key else {
            let result=SecItemDelete(q as CFDictionary)
            guard result==errSecSuccess || result==errSecItemNotFound else{throw MasterFailure.vault}
            return
        }
        let fields:[String:Any]=[kSecValueData as String:Data(key.utf8),
                                  kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status=SecItemUpdate(q as CFDictionary,fields as CFDictionary)
        if status==errSecItemNotFound {
            q.merge(fields){_,new in new}
            guard SecItemAdd(q as CFDictionary,nil)==errSecSuccess else{throw MasterFailure.vault}
        } else if status != errSecSuccess {throw MasterFailure.vault}
    }
}

enum MasterFailure:Error {
    case key,vault,offline,credit,busy,unexpected,access
    static func validate(_ status:Int)throws {
        switch status {
        case 200:return
        case 401:throw Self.key
        case 402:throw Self.credit
        case 403:throw Self.access
        case 429,500...599:throw Self.busy
        default:throw Self.unexpected
        }
    }
    func label(_ en:Bool)->String {
        switch self {
        case .key:return en ? "Check your API key.":"请检查 API Key。"
        case .vault:return en ? "Keychain unavailable.":"无法访问钥匙串。"
        case .credit:return en ? "Insufficient API balance.":"API 余额不足。"
        case .busy:return en ? "DeepSeek is busy.":"DeepSeek 暂时繁忙。"
        case .access:return en ? "Access denied.":"当前密钥没有访问权限。"
        case .offline:return en ? "Couldn’t reach DeepSeek.":"没连上 DeepSeek。"
        case .unexpected:return en ? "Unexpected DeepSeek response.":"DeepSeek 返回异常。"
        }
    }
}

struct CloudMessage:Codable,Equatable,Sendable {
    let role:String
    let content:String
    init(_ role:String,_ text:String){self.role=role;content=text}
}
enum CloudMode:Sendable {case chat,atlas,checkFlash,checkPro}
struct CloudRequest:Sendable {
    let mode:CloudMode
    var messages:[CloudMessage]
    var proChat=false
    var planEnabled=false
    var model:String {(mode == .atlas || mode == .checkPro || (mode == .chat && proChat)) ? "deepseek-v4-pro":"deepseek-flash"}
    var toolsAllowed=true
    var writesAllowed=true
    var outlineAllowed=false
    func body()throws->Data {
        var payload:[String:Any]=["model":model,"stream":true,"max_tokens":mode == .chat ? 1200:32,
            "thinking":["type":"disabled"],"messages":messages.map{["role":$0.role,"content":$0.content]}]
        if mode == .chat && toolsAllowed {
            func function(_ name:String,_ text:String,_ choices:[String]=[])->[String:Any] {
                var parameters:[String:Any]=["type":"object","properties":[String:String](),"additionalProperties":false]
                if !choices.isEmpty {
                    parameters["properties"]=["category":["type":"string","enum":choices] as [String:Any]]
                    parameters["required"]=["category"]
                }
                return ["type":"function","function":["name":name,"description":text,"parameters":parameters] as [String:Any]]
            }
            var tools=[
                QueryIntent.function,
                function("company","Suggest a real person for an outing using local meeting history. Never guess names."),
                function("today","Show today's unfinished tasks from this device, only on request.")]
            if writesAllowed {
                tools.append(SkillCommand.function)
                if planEnabled {tools.append(PlanOperation.function)}
                if outlineAllowed {
                    let steps:[String:Any]=["type":"array","items":["type":"string"],"minItems":2,"maxItems":4]
                    let parameters:[String:Any]=["type":"object","additionalProperties":false,"required":["steps"],"properties":["steps":steps]]
                    let method:[String:Any]=["name":"outline","description":"Suggest two to four concrete, brief, independent steps for the requested goal. No invented people, claims, dates or amounts. User reviews and chooses which steps to keep.","parameters":parameters]
                    tools.append(["type":"function","function":method])
                }
                tools.append(function("review","Offer to save the user's own current text for review. Only for an explicit personal wish, lesson, inspiration, mood, or first experience.",["wish","lesson","inspiration","mood","first"]))
            }
            payload["tools"]=tools
        }
        return try JSONSerialization.data(withJSONObject:payload)
    }
}
enum CloudResult:Equatable,Sendable {
    case plan(PlanOperation)
    case text(String),company,today,review(String),lookup(QueryIntent),propose([SkillCommand]),outline([String])
    static func tool(_ tool:String,_ input:String)throws->Self {
        guard let data=try? JSONSerialization.jsonObject(with:Data(input.utf8)) as? [String:Any] else{throw MasterFailure.unexpected}
        if tool=="plan",let edit=PlanOperation(data){return .plan(edit)}
        if tool=="outline",data.count==1,let rows=data["steps"] as? [String],(2...4).contains(rows.count),
           Set(rows.map{$0.clean.folded}).count==rows.count,rows.allSatisfy({(2...70).contains($0.clean.count) && !$0.hasAny(["\n","http","://","@","<|","¥","￥","$"]) && ChatVoice.readable($0)==$0.clean}){
            return .outline(rows.map(\.clean))
        }
        if tool=="propose",let actions=SkillCommand.decode(data){return .propose(actions)}
        if tool=="lookup",let query=QueryIntent(data){return .lookup(query)}
        if tool=="company" && data.isEmpty {return .company}
        if tool=="today" && data.isEmpty {return .today}
        if tool=="review",data.count==1,let k=data["category"] as? String,
           let code=["mood":"A","lesson":"B","inspiration":"C","first":"D","wish":"E"][k] {return .review(code)}
        throw MasterFailure.unexpected
    }
}

// Reject incomplete SSE, unknown actions and additional tool calls.
struct MasterStream {
    private var answer="",name="",args="",finish="",size=0
    private(set) var complete=false
    private var call=false
    mutating func accept(_ line:String)throws->String? {
        guard line.hasPrefix("data:") else{return nil}
        let data=String(line.dropFirst(5)).clean
        if data=="[DONE]" {complete=true;return nil}
        size+=data.utf8.count
        guard size<2_000_000,let root=try JSONSerialization.jsonObject(with:Data(data.utf8)) as? [String:Any],
              let choices=root["choices"] as? [[String:Any]],choices.count<=1 else{throw MasterFailure.unexpected}
        guard let choice=choices.first else{return nil}
        if let reason=choice["finish_reason"] as? String {finish=reason}
        guard let delta=choice["delta"] as? [String:Any] else{return nil}
        if let calls=delta["tool_calls"] as? [[String:Any]] {
            for part in calls {
                guard part["index"] as? Int==0,let f=part["function"] as? [String:Any] else{throw MasterFailure.unexpected}
                call=true
                name+=(f["name"] as? String ?? "")
                args+=(f["arguments"] as? String ?? "")
                guard name.count<=60,args.utf8.count<=4096 else{throw MasterFailure.unexpected}
            }
        }
        if let fragment=delta["content"] as? String,!fragment.isEmpty,!call {
            answer+=fragment
            guard answer.count<6000 else{throw MasterFailure.unexpected}
            return answer
        }
        return nil
    }
    func result()throws->CloudResult {
        guard complete else{throw MasterFailure.unexpected}
        if finish=="tool_calls" && call {return try .tool(name,args)}
        guard finish=="stop",!call,!answer.clean.isEmpty else{throw MasterFailure.unexpected}
        return .text(answer.clean)
    }
}

typealias MasterProgress = @Sendable (String) async -> Void
protocol MasterProvider:Sendable {
    func reply(_ request:CloudRequest,personal:Bool,progress:@escaping MasterProgress) async throws -> CloudResult
}
private final class NoRedirect:NSObject,URLSessionTaskDelegate {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void){completionHandler(nil)}
}
struct DeepSeek:MasterProvider {
    static let session:URLSession = {
        let c=URLSessionConfiguration.ephemeral
        c.urlCache=nil;c.httpCookieStorage=nil;c.urlCredentialStorage=nil;c.waitsForConnectivity=false
        c.timeoutIntervalForRequest=16;c.timeoutIntervalForResource=45
        return URLSession(configuration:c,delegate:NoRedirect(),delegateQueue:nil)
    }()
    func reply(_ request:CloudRequest,personal:Bool,progress:@escaping MasterProgress)async throws->CloudResult {
        try Task.checkCancellation()
        return try await send(request,key:MasterKey.read(personal),progress:progress)
    }
    func connect(_ input:String,personal:Bool)async throws {
        let key=try input.isEmpty ? MasterKey.read(personal):input
        guard key.utf8.count>=12,key.utf8.count<=256,key.allSatisfy({$0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0))}) else{throw MasterFailure.key}
        for mode in [CloudMode.checkFlash,.checkPro] {
            try Task.checkCancellation()
            let probe=CloudRequest(mode:mode,messages:[CloudMessage("user","Reply with just OK")])
            guard case .text(_)=try await send(probe,key:key,progress:{_ in}) else{throw MasterFailure.unexpected}
        }
        try Task.checkCancellation()
        if !input.isEmpty {try MasterKey.commit(input,space:personal)}
    }
    private func send(_ call:CloudRequest,key:String,progress:@escaping MasterProgress)async throws->CloudResult {
        var req=URLRequest(url:URL(string:"https://api.deepseek.com/chat/completions")!)
        req.httpMethod="POST";req.setValue("Bearer "+key,forHTTPHeaderField:"Authorization")
        req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        req.setValue("text/event-stream",forHTTPHeaderField:"Accept")
        req.httpBody=try call.body()
        do {
            try Task.checkCancellation()
            let (bytes,response)=try await Self.session.bytes(for:req)
            defer {bytes.task.cancel()}
            try MasterFailure.validate((response as? HTTPURLResponse)?.statusCode ?? 0)
            var stream=MasterStream()
            var last=Date.distantPast
            for try await line in bytes.lines {
                try Task.checkCancellation()
                if let fragment=try stream.accept(line),Date().timeIntervalSince(last)>0.05 {
                    await progress(fragment);last=Date()
                }
                if stream.complete {break}
            }
            return try stream.result()
        } catch is URLError {throw MasterFailure.offline}
    }
}

// The model can propose a read-only query. No table contents, identifiers,
// SQL, executable text or claimed numbers cross this interface.
struct QueryIntent:Equatable,Sendable {
    let source:String,metric:String,group:String,period:String
    static let options=[
        "source":["meetups","spending","tasks","gifts","wardrobe","saved","wishes","journal","stock","losses","applications","outfits","movies","books","music","income"],
        "metric":["count","sum","average","unseen","wears","cost_per_wear","completed","pending"],
        "group":["none","person","place","category","month","weekday","track"],
        "period":["all","today","yesterday","week","last_week","month","last_month","year","last_year","quarter","half_year","last_30_days"]
    ]
    static var function:[String:Any] {
        let fields=options.mapValues{["type":"string","enum":$0] as [String:Any]}
        let params:[String:Any]=["type":"object","properties":fields,"required":Array(options.keys).sorted(),"additionalProperties":false]
        let method:[String:Any]=["name":"lookup","description":"Propose looking up the user's own saved life data. Select dimensions, never invent results. For friends not seen in a long time use meetups/unseen/person/all. Use only if all requested constraints can be represented. Ask a short clarification if ambiguous.","parameters":params]
        return ["type":"function","function":method]
    }
    init?(_ args:[String:Any]) {
        guard args.count==Self.options.count,let fields=args as? [String:String],
              fields.allSatisfy({Self.options[$0.key]?.contains($0.value)==true}) else{return nil}
        source=fields["source"]!;metric=fields["metric"]!;group=fields["group"]!;period=fields["period"]!
    }
    func plan()->AtlasPlan?{
        var p:AtlasPlan
        switch source{
        case "meetups":p = .meetings
        case "spending":p=AtlasPlan(kind:.expense)
        case "income":p=AtlasPlan(kind:.finance,desk:"income")
        case "tasks":p=AtlasPlan(kind:.task)
        case "wardrobe":p=AtlasPlan(kind:.things,desk:"closet")
        case "saved":p=AtlasPlan(kind:.clips)
        case "wishes":p=AtlasPlan(kind:.wish)
        case "journal":p=AtlasPlan(kind:.journal)
        case "stock","losses":p=AtlasPlan(kind:.things);p.stockMode=source
        case "applications":p=AtlasPlan(kind:.application)
        case "outfits":p=AtlasPlan(kind:.outfit)
        case "movies","books","music":p=AtlasPlan(kind:.note,desk:source=="movies" ? "film":source=="books" ? "reading":"music")
        case "gifts":p=AtlasPlan(kind:.gift)
        default:return nil
        }
        p.group=AtlasGroup(rawValue:group)
        switch metric{
        case "sum","average":
            guard ["gifts","spending","income","stock","losses","wardrobe"].contains(source) else{return nil}
            p.metric = source=="spending" ? .share:.price;p.average=metric=="average"
        case "completed","pending":
            guard source=="tasks" || source=="wishes" else{return nil};p.status=metric=="completed"
        case "unseen":
            guard source=="meetups",period=="all",group=="person" else{return nil}
            p.gapDays=0
        case "wears","cost_per_wear":
            guard source=="wardrobe" else{return nil};p.metric=metric=="wears" ? .wears:.perWear;p.group = .entry
        default:break
        }
        if p.stockMode != nil && (p.group != nil || p.metric != .price || p.average || (source=="stock" && period != "all")) {return nil}
        let windows:[String:AtlasWindow]=["today":.days(1),"yesterday":.priorDay(1),"week":.week(0),"last_week":.week(-1),"month":.month(0),"last_month":.month(-1),"year":.year(0),"last_year":.year(-1),"quarter":.months(3),"half_year":.months(6),"last_30_days":.days(30)]
        p.window=windows[period] ?? .all
        return p
    }
}
