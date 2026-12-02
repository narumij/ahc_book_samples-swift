// ==== LICENSE BEGIN ====
// ahc_book_samples
// https://github.com/thun-c/ahc_book_samples
//
// MIT License
//
// Copyright (c) 2026 Eita Aoki
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.
// ==== LICENSE END ====

// このファイルは ahc_book_samples の 02_intro/src/01_greedy.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation

let D = 365 // 日数
let CN = 26 // コンテストの種類数
nonisolated(unsafe) var c = [Int](repeating: 0, count: CN) // コンテストの満足度の下がりやすさ
nonisolated(unsafe) var s = [[Int]](repeating: [Int](repeating: 0, count: CN), count: D) // ある日付にコンテストを開催したときの満足度の増加量

func input() {
    let tmp = Int.stdin // Dは固定値なので読み飛ばす
    _ = tmp
    for i in 0..<CN {
        c[i] = Int.stdin
    }
    for i in 0..<D {
        for j in 0..<CN {
            s[i][j] = Int.stdin
        }
    }
}

let INF: Int64 = 1_000_000_000 // あり得ないぐらい大きなスコアの例を用意しておく

// C++版と同じく、代入で状態をコピーできるようにstructを使う。
struct State {
    var evaluated_score_: Int64 // 探索上で評価したスコア
    var day_: Int // 日付
    var last_days_: [Int] // 各コンテストを最後に開いた日付

    init() {
        evaluated_score_ = 1_000_000
        day_ = 0
        last_days_ = [Int](repeating: -1, count: CN)
    }

    // 終了判定
    func isDone() -> Bool {
        return self.day_ == D
    }

    // 指定したactionで状態を1手進め、評価する
    mutating func advance(_ action: Int) {
        self.evaluated_score_ += Int64(s[self.day_][action])
        self.last_days_[action] = self.day_
        for i in 0..<CN {
            self.evaluated_score_ -= Int64(c[i] * (self.day_ - self.last_days_[i]))
        }
        self.day_ += 1
    }

    // 現在の状況で可能な操作を全て取得する
    func legalActions() -> [Int] {
        var actions: [Int] = []
        for action in 0..<CN {
            actions.append(action)
        }
        return actions
    }
}

// 貪欲法で操作列を決定する
func greedy(_ state: State) -> [Int] {
    var best_actions: [Int] = []
    var now_state = state
    while !now_state.isDone() {
        var best_score = -INF // 絶対にありえない小さな値でベストスコアを初期化する
        var best_action = -1 // ありえない行動で初期化する
        let legal_actions = now_state.legalActions()
        for action in legal_actions {
            var next_state = now_state
            next_state.advance(action)
            if next_state.evaluated_score_ > best_score {
                best_score = next_state.evaluated_score_
                best_action = action
            }
        }
        best_actions.append(best_action)
        now_state.advance(best_action)
    }
    FileHandle.standardError.write(Data("score: \(now_state.evaluated_score_)\n".utf8))
    return best_actions
}

// 解を出力する
func output(_ actions: [Int]) {
    for action in actions {
        // コンテストを0-indexedで計算していたため、1-indexedで出力する
        print(action + 1)
    }
}

func main() {
    input()
    let state = State()
    let actions = greedy(state)
    output(actions)
}

main()
