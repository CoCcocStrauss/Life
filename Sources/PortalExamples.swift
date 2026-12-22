import Foundation
// Called by Book.sample only. Personal spaces never get suggested readings.
func portalExamples(_ now:Date)->[Item] {
    var rows=[Item]()
    let series=[[54.8,54.5,54.9,54.7,54.4,54.5,54.6],[5.7,5.3,5.5,5.6,5.1,5.2,5.4]]
    for (i,values) in series.enumerated(){
        for (j,value) in values.enumerated(){
            rows.append(Item(kind:.measure,text:i==0 ? "体重":"血糖",english:i==0 ? "Weight":"Glucose",date:shiftDay(now,j-6),measure:String(value),unit:i==0 ? "kg":"mmol/L",restricted:true))
        }
    }
    for i in [-6,-5,-3,-2,-1]{
        let clear=i != -6 && i != -3
        let a=BreathLog(symptoms:clear ? []:i == -6 ? [0]:[1,2],clear:clear,night:i == -3,limited:false,uses:clear ? 0:1)
        rows.append(Item(kind:.care,text:"哮喘  "+a.summary(false),english:"Asthma  "+a.summary(true),date:shiftDay(now,i),file:Detail(desk:"asthma"),restricted:true,breathing:a))
    }
    rows += [
        Item(kind:.wish,text:"银色旁轴相机",english:"Silver rangefinder",date:shiftDay(now,-28),cents:280000,file:Detail(desk:"buy")),
        Item(kind:.wish,text:"短款羊毛大衣",english:"Short wool coat",date:shiftDay(now,-14),cents:96000,file:Detail(desk:"buy")),
        Item(kind:.wish,text:"学会自由泳",english:"Learn freestyle",date:shiftDay(now,-9),file:Detail(desk:"learn")),
        Item(kind:.wish,text:"一个人去看烟花大会",english:"See the fireworks alone",date:shiftDay(now,-6),file:Detail(desk:"try")),
        Item(kind:.application,text:"南岸工作室",english:"Southbank Studio",date:shiftDay(now,-3),stage:1),
        Item(kind:.application,text:"山谷书店",english:"Valley Books",date:shiftDay(now,-6),stage:2),
        Item(kind:.things,text:"直筒西裤",english:"Straight trousers",file:Detail(desk:"closet")),
        Item(kind:.things,text:"燕麦色针织衫",english:"Oatmeal knit",file:Detail(desk:"closet")),
        Item(kind:.note,text:"清晨四点",english:"Four in the Morning",done:true,file:Detail(desk:"music",marker:"01:18"),review:WorkReview(by:"南岸  2024",status:2,favorite:true,stars:5))
    ]
    return rows
}
