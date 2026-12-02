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

// このファイルは ahc_book_samples の 03_koutiku/src/06_hash_beam.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation
import MT19937

let N = 30
let ALL_BALL_SIZE = N * (N + 1) / 2

let BEAM_WIDTH = 80
let TARGET_COEFFICIENT = 600

// 座標(x,y)に対応するピラミッドのインデックスを返す
func getPyramidIndex(_ x: Int, _ y: Int) -> Int {
  return x * (x + 1) / 2 + y
}

typealias Hash = UInt64
nonisolated(unsafe) var rng = mt19937_64(seed: 0)

nonisolated(unsafe) var b: [[Int]] = []
nonisolated(unsafe) var index_hash = [Hash](repeating: 0, count: ALL_BALL_SIZE)
nonisolated(unsafe) var sorted_hash = [Hash](repeating: 0, count: ALL_BALL_SIZE)

func input() {
  b = [[Int]](repeating: [], count: N)
  for x in 0..<N {
    b[x] = [Int](repeating: 0, count: x + 1)
    for y in stride(from: 0, through: x, by: 1) {
      b[x][y] = Int.stdin  // ボールの位置を入力
    }
  }
}

func preprocess() {
  for x in 0..<N {
    for y in stride(from: 0, through: x, by: 1) {
      index_hash[getPyramidIndex(x, y)] = rng.next()
      sorted_hash[getPyramidIndex(x, y)] = rng.next()
    }
  }
}

// 状態遷移を行うために必要な情報
// (x1,y1)のボールを(x2,y2)のボールと入れ替える
struct Action {
  var x1: Int
  var y1: Int
  var x2: Int
  var y2: Int

  init(_ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int) {
    self.x1 = x1
    self.y1 = y1
    self.x2 = x2
    self.y2 = y2
  }
}

struct State {
  var evaluated_score_ = 0  // 探索上で評価したスコア
  var b_: [[Int]] = []  // ボール番号
  var positions_ = [(Int, Int)](repeating: (0, 0), count: ALL_BALL_SIZE)  // ボール番号に対応する座標
  var target_ball_ = 0  // 今正しい位置に置きたいボール番号
  var p_ = 0  // 初期値から見たi*ボールiの高さの相対値の総和
  var hash_: Hash = 0  // ハッシュ値

  var actions_: [Action] = []
  init() {
    b_ = b

    for x in 0..<N {
      for y in stride(from: 0, through: x, by: 1) {
        positions_[b_[x][y]] = (x, y)
      }
    }

    let new_target_ball = getTarget(0)
    self.p_ = 0
    self.target_ball_ = new_target_ball
    self.evaluated_score_ = 0
    self.hash_ = 0
  }

  // 現在の状況で可能な操作を全て取得する
  func legalActions() -> [Action] {
    // 探索終了状態では参照せずに空操作を返す
    if isDone() {
      return []
    }

    var actions: [Action] = []
    let (x, y) = positions_[target_ball_]

    if canMoveLeft(x, y) {
      actions.append(Action(x, y, x - 1, y - 1))
    }
    if canMoveRight(x, y) {
      actions.append(Action(x, y, x - 1, y))
    }
    return actions
  }

  // 終了判定
  func isDone() -> Bool {
    return self.target_ball_ == ALL_BALL_SIZE
  }

  // actionを実行して次の状態に遷移する
  mutating func advance(_ action: Action) {
    p_ += b_[action.x2][action.y2] - b_[action.x1][action.y1]
    hash_ ^= index_hash[getPyramidIndex(action.x1, action.y1)]

    swapBalls(action.x1, action.y1, action.x2, action.y2)
    let new_target_ball = getTarget(target_ball_)
    // 今運んでいるボールが揃ってない時
    if target_ball_ == new_target_ball {
      hash_ ^= index_hash[getPyramidIndex(action.x2, action.y2)]
    }
    // 今運んでいるボールが揃った時
    else {
      hash_ ^= sorted_hash[getPyramidIndex(action.x2, action.y2)]

      if new_target_ball < ALL_BALL_SIZE {
        let (new_x, new_y) = positions_[new_target_ball]
        hash_ ^= index_hash[getPyramidIndex(new_x, new_y)]
      }
    }
    target_ball_ = new_target_ball
    evaluated_score_ = TARGET_COEFFICIENT * target_ball_ + p_
  }

  mutating func swapBalls(_ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int) {
    let b1 = b_[x1][y1]
    let b2 = b_[x2][y2]
    b_[x1][y1] = b2
    b_[x2][y2] = b1
    positions_[b2] = (x1, y1)
    positions_[b1] = (x2, y2)
  }

  func canMoveLeft(_ x: Int, _ y: Int) -> Bool {
    return y > 0 && b_[x - 1][y - 1] > b_[x][y]
  }

  func canMoveRight(_ x: Int, _ y: Int) -> Bool {
    return y < x && b_[x - 1][y] > b_[x][y]
  }

  func getTarget(_ target_ball: Int) -> Int {
    var target_ball = target_ball
    while target_ball < ALL_BALL_SIZE {
      let (x, y) = positions_[target_ball]
      if canMoveLeft(x, y) || canMoveRight(x, y) {
        break
      } else {
        target_ball += 1
      }
    }
    return target_ball
  }
}

func > (_ state_1: State, _ state_2: State) -> Bool {
  return state_1.evaluated_score_ > state_2.evaluated_score_
}

// ビーム幅を指定してビームサーチで操作列を決定する
func beamSearch(_ state: State, _ beam_width: Int) -> [Action] {
  var now_beam: [State] = []
  var best_state = State()
  var hash_set: Set<Hash> = []
  now_beam.append(state)
  hash_set.insert(state.hash_)
  while true {
    var next_beam: [State] = []
    for now_state in now_beam {
      let legal_actions = now_state.legalActions()
      for action in legal_actions {
        var next_state = now_state
        next_state.advance(action)
        if hash_set.contains(next_state.hash_) {
          continue
        }
        hash_set.insert(next_state.hash_)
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
func output(_ answer: [Action]) {
  print(answer.count)
  for action in answer {
    print(action.x1, action.y1, action.x2, action.y2)
  }
}

func main() {
  input()
  preprocess()
  let state = State()
  let answer = beamSearch(state, BEAM_WIDTH)
  FileHandle.standardError.write(Data("action count: \(answer.count)\n".utf8))
  output(answer)
}

main()
