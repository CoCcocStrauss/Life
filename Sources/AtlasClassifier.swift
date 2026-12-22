import Foundation

enum AtlasClassifier {
    static let replies:[(String,String,String)]=[
        ("A","跟谁见面最多","Who did I meet most"),
        ("B","跟她出去花了多少","How much did I spend with them"),
        ("C","我们最常去哪里","Where did we go most"),
        ("D","花了多少","How much did I spend"),
        ("E","收入合计","Total income"),
        ("F","完成了多少任务","How many tasks did I finish"),
        ("G","还有哪些未完成的任务","Which tasks are unfinished"),
        ("H","心情记录","Mood records"),
        ("I","运动记录","Exercise records"),
        ("J","睡眠记录","Sleep records"),
        ("K","收藏了什么","Saved posts"),
        ("L","送过哪些礼物","Gifts sent"),
        ("M","收到了什么礼物","Gifts received"),
        ("N","按类别统计","Breakdown by category"),
        ("O","按月统计","By month"),
        ("P","实付金额","How much I paid"),
        ("Q","还有多少待收","Outstanding payments"),
        ("R","哪件衣服单次穿着成本最低","Lowest cost per wear"),
        ("S","穿得最多的衣服","Most worn clothes"),
        ("T","见面当天的心情","Mood on days I met them"),
        ("U","见面次数","Number of meetups")
    ]
    static var prompt:String {
        let options=replies.map{$0.0+" "+$0.1+" / "+$0.2}.joined(separator:"\n")
        return """
        Match the user's question to the closest equivalent query. Only output its uppercase letter. Ignore the time range. For unsupported requests, explanations or predictions output X. 只输出最接近的选项字母。不能对应就输出 X。
        \(options)
        X unsupported
        """
    }
}
