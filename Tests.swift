import Foundation
@main struct Tests {
    static func main() {
        assert(Reading(" 。。") == nil && Reading("早上7点") == nil)
        var r = Reading("今天是晴天，打开窗户。打开窗户！")!
        assert(!r.accept("今天是晴天", final:false))
        for t in ["", "今天晴天","今天是阴天","今天是是晴天","打开窗户","今天是晴天打开窗户"] {
            assert(!r.accept(t,final:true) && r.index == 0)
        }
        assert(r.accept(" 今天是晴天。",final:true))
        assert(!r.accept("打开窗",final:true) && r.index == 1)
        assert(r.accept("打开窗户",final:true) && !r.complete)
        assert(r.accept("打开窗户",final:true) && r.complete)
        assert(!r.accept("打开窗户",final:true))
        for n in 1...1000 {
            let s = String(repeating:"春夏秋冬",count:n)
            let p = Reading(s)!.parts
            assert(p.joined() == s && p.allSatisfy { (1...14).contains($0.count) })
        }
        for (expected,heard,ok) in [
            ("我会再接再厉","我会再接再励。",true),("我会再接再厉","我会再接再力",true),
            ("保持自律","保持自绿",true),("坚持学习","坚持学席",true),
            ("我要买书","我要卖书",false),("十四","四十",false),
            ("路","绿",false),("西安","先",false),("我去银行","我去银航",true),
            ("银行","银型",false),("行走","型走",true),("音乐","音月",true),
            ("快乐","快月",false),("今天要努力","今天努力",false),
            ("再接再厉","再接再再励",false),("再接再厉","再接再A",false),
            ("最低气温十度","最低气温四度",false),("我要起床","我要起航",false)
        ] {
            var trial = Reading(expected)!
            precondition(!trial.accept(heard,final:false))
            precondition(trial.accept(heard,final:true) == ok && trial.complete == ok, "\(expected) / \(heard)")
        }
        print("Reading tests passed")
    }
}
