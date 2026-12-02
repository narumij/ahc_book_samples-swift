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

// このファイルは ahc_book_samples の 02_intro/src/05_filter_beam.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation

let D = 365  // 日数
let CN = 26  // コンテストの種類数
nonisolated(unsafe) var c = [Int](repeating: 0, count: CN)  // コンテストの満足度の下がりやすさ
nonisolated(unsafe) var s = [[Int]](repeating: [Int](repeating: 0, count: CN), count: D)  // ある日付にコンテストを開催したときの満足度の増加量
nonisolated(unsafe) var s_contests = [[(Int, Int)]](
  repeating: [(Int, Int)](repeating: (0, 0), count: CN), count: D)

func input() {
  let tmp = Int.stdin  // Dは固定値なので読み飛ばす
  _ = tmp
  for i in 0..<CN {
    c[i] = Int.stdin
  }
  for i in 0..<D {
    for j in 0..<CN {
      s[i][j] = Int.stdin
      s_contests[i][j] = (s[i][j], j)
    }
  }
}

func preprocess() {
  for i in 0..<D {
    s_contests[i].sort { $0.0 != $1.0 ? $0.0 > $1.0 : $0.1 > $1.1 }
  }
}

let INF = 1_000_000_000  // あり得ないぐらい大きなスコアの例を用意しておく

// コンテストが開催されなかった期間の満足度減少の係数を計算する
func dayCumsum(_ last_day: Int, _ now_day: Int) -> Int {
  let elapsed = now_day - last_day
  _ = elapsed
  var sum = 0
  for d in stride(from: last_day + 1, through: now_day - 1, by: 1) {
    sum += d - last_day
  }
  return sum
}

struct State {
  var actual_score_: Int  // 実際のスコア
  var evaluated_score_: Int  // 探索上で評価したスコア
  var day_: Int  // 日付
  var last_days_: [Int]  // 各コンテストを最後に開いた日付
  var actions_: [Int]  // 操作の履歴
  init() {
    actual_score_ = 1_000_000
    evaluated_score_ = actual_score_
    day_ = 0
    last_days_ = [Int](repeating: -1, count: CN)
    actions_ = []
  }

  // 終了判定
  func isDone() -> Bool {
    return self.day_ == D
  }

  // 指定したactionで状態を1手進め、評価する
  mutating func advance(_ action: Int) {
    self.actual_score_ += s[self.day_][action]
    self.last_days_[action] = self.day_
    for i in 0..<CN {
      self.actual_score_ -= c[i] * (self.day_ - self.last_days_[i])
    }
    self.evaluated_score_ = self.actual_score_
    for i in 0..<CN {
      var check_day = self.day_ + 4
      if check_day >= D {
        check_day = D - 1
      }
      let score_gap =
        dayCumsum(
          self.last_days_[i], check_day + 1)
        - dayCumsum(
          self.last_days_[i], self.day_ + 1)
      self.evaluated_score_ -= c[i] * score_gap
    }
    self.day_ += 1
  }

  // 現在の状況で可能な操作を全て取得する
  func legalActions() -> [Int] {
    var actions: [Int] = []
    let threshold = Double(s_contests[self.day_][0].0) * 0.8
    for action in 0..<CN / 2 {
      let (score, contest) = s_contests[self.day_][action]
      if Double(score) < threshold {
        break
      }
      actions.append(contest)
    }
    return actions
  }
}

func > (_ state_1: State, _ state_2: State) -> Bool {
  return state_1.evaluated_score_ > state_2.evaluated_score_
}

// ビーム幅を指定してビームサーチで操作列を決定する
func beamSearch(_ state: State, _ beam_width: Int) -> [Int] {
  var now_beam: [State] = []
  var best_state = State()

  now_beam.append(state)
  while true {
    var next_beam: [State] = []
    for now_state in now_beam {
      let legal_actions = now_state.legalActions()
      for action in legal_actions {
        var next_state = now_state
        next_state.advance(action)
        next_state.actions_.append(action)
        next_beam.append(next_state)
      }
    }
    next_beam.sort { $0 > $1 }
    next_beam = Array(next_beam.prefix(min(beam_width, next_beam.count)))

    now_beam = next_beam
    best_state = now_beam[0]

    if best_state.isDone() {
      break
    }
  }
  return best_state.actions_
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
  preprocess()
  let state = State()

  let actions = beamSearch(state, 1300)
  output(actions)
}

main()
