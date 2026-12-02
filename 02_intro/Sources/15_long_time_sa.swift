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

// このファイルは ahc_book_samples の 02_intro/src/15_long_time_sa.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation
import MT19937

let D = 365  // 日数
let CN = 26  // コンテストの種類数
nonisolated(unsafe) var c = [Int](repeating: 0, count: CN)  // コンテストの満足度の下がりやすさ
nonisolated(unsafe) var s = [[Int]](repeating: [Int](repeating: 0, count: CN), count: D)  // ある日付にコンテストを開催したときの満足度の増加量

struct Timer {
  var start: Date

  init() {
    start = Date()
  }

  mutating func reset() {
    start = Date()
  }

  //@brief プログラムの実行時間を取得する
  //@return プログラムの実行時間(秒)
  func getTime() -> Double {
    let now = Date()
    return now.timeIntervalSince(start)
  }
}

// startからendまでの範囲でprogressに応じ、最初に急激に減少、その後緩やかに減少した値をとる
func exponentialDecrease(_ start: Double, _ end: Double, _ progress: Double) -> Double {
  return pow(start, 1.0 - progress) * pow(end, progress)
}

nonisolated(unsafe) var timer = Timer()

func input() {
  let tmp = Int.stdin  // Dは固定値なので読み飛ばす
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

let INF = 1_000_000_000  // あり得ないぐらい大きなスコアの例を用意しておく
// 同じseedを使う。C++版のmt19937とは乱数列が異なる。
nonisolated(unsafe) var rng = mt19937_64(seed: 0)
func real_rng(_ rng: inout mt19937_64) -> Double {
  Double.random(in: 0..<1, using: &rng)
}
// コンテストが開催されなかった期間の満足度の下がり具合は、
// c[i]*(1+2+3+...+(elapsed-1))
// で表される
// (1+2+3+...+(elapsed-1))は、和の公式により
// elapsed*(elapsed-1)/2
// と計算できるので、これを計算する
func dayCumsum(_ last_day: Int, _ now_day: Int) -> Int {
  let elapsed = now_day - last_day
  return elapsed * (elapsed - 1) / 2
}

struct State {
  var evaluated_score_: Int  // 探索上で評価したスコア
  var day_: Int  // 日付
  var last_days_: [Int]  // 各コンテストを最後に開いた日付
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
    self.evaluated_score_ += s[self.day_][action]
    self.last_days_[action] = self.day_
    for i in 0..<CN {
      self.evaluated_score_ -= c[i] * (self.day_ - self.last_days_[i])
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
    var best_score = -INF  // 絶対にありえない小さな値でベストスコアを初期化する
    var best_action = -1  // ありえない行動で初期化する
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
  return best_actions
}

struct LocalSearchSolver {
  // contests_[d]はd日目に開かれるコンテスト
  var contests_: [Int]
  var best_contests_: [Int]
  init(_ contests: [Int]) {
    self.contests_ = contests
    self.best_contests_ = contests
  }

  // 全体のスコアを計算する
  func computeWholeScore() -> Int {
    var score = 1_000_000
    var lst = [Int](repeating: -1, count: CN)
    for d in 0..<D {
      let bef_lst = lst[contests_[d]]
      lst[contests_[d]] = d
      score += s[d][contests_[d]]
      score -= c[contests_[d]] * dayCumsum(bef_lst, d)
    }
    for i in 0..<CN {
      score -= c[i] * dayCumsum(lst[i], D)
    }
    return score
  }

  // 焼きなまし法でコンテストを決定する
  mutating func simulatedAnnealing() {
    let start_temperature: Double = 1_000_000
    let end_temperature: Double = 100
    var now_score = computeWholeScore()
    var best_score = now_score
    let end_time: Double = 1.9 * 10  // 制限時間を無視して10倍にしてみる
    var cnt = 0
    while true {
      let elapsed_time: Double = timer.getTime()
      if elapsed_time > end_time {
        break
      }
      let temperature: Double = exponentialDecrease(
        start_temperature, end_temperature, elapsed_time / end_time)
      let coin = Int(rng.next() % UInt64(2))
      if coin == 0 {
        // 特定の日付のコンテストを異なるコンテストにする
        let day = Int(rng.next() % UInt64(D))
        let next_contest = Int(rng.next() % UInt64(CN))
        let before_contest = contests_[day]
        if before_contest == next_contest {
          continue
        }
        contests_[day] = next_contest
        let next_score = computeWholeScore()
        let diff = next_score - now_score
        if diff > 0 || exp(Double(diff) / temperature) > real_rng(&rng) {
          now_score = next_score
          if next_score > best_score {
            best_score = next_score
            best_contests_ = contests_
          }
        } else {
          // 状態を元に戻す
          contests_[day] = before_contest
        }
      } else {
        // 2つの日付のコンテストを入れ替える
        let day1 = Int(rng.next() % UInt64(D))
        let day2 = Int(rng.next() % UInt64(D))
        if contests_[day1] == contests_[day2] {
          continue
        }
        contests_.swapAt(day1, day2)
        let next_score = computeWholeScore()
        let diff = next_score - now_score
        if diff > 0 || exp(Double(diff) / temperature) > real_rng(&rng) {
          now_score = next_score
          if next_score > best_score {
            best_score = next_score
            best_contests_ = contests_
          }
        } else {
          // 状態を元に戻す
          contests_.swapAt(day1, day2)
        }
      }
      cnt += 1
    }
    FileHandle.standardError.write(Data("cnt: \(cnt)\n".utf8))
  }
}

// 解を出力する
func output(_ actions: [Int]) {
  for action in actions {
    // コンテストを0-indexedで計算していたため、1-indexedで出力する
    print(action + 1)
  }
}

func main() {
  // Swiftのグローバル変数は遅延初期化されるため、入力より前に計時を開始する。
  timer.reset()
  input()
  let state = State()
  let actions = greedy(state)
  var solver = LocalSearchSolver(actions)
  solver.simulatedAnnealing()
  output(solver.best_contests_)
}

main()
