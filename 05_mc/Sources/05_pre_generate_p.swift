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

// このファイルは ahc_book_samples の 05_mc/src/05_pre_generate_p.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation
import Collections
import MT19937

let EMPTY = 0
let STRAWBERRY = 1
let WATERMELON = 2
let PUMPKIN = 3
let N = 10
let BOARD_SIZE = N * N
let T = 100
let BACKWARD = 0
let RIGHT = 1
let FORWARD = 2
let LEFT = 3
let dy = [1, 0, -1, 0]
let dx = [0, 1, 0, -1]
let MAX_PLAYOUT_NUM = 500
let dirs: [Character] = ["B", "R", "F", "L"]

nonisolated(unsafe) var f = [Int](repeating: 0, count: T)  // 各ターンで追加されるキャンディの種類

nonisolated(unsafe) var p_for_playout_t = [[Int]](
  repeating: [Int](repeating: 0, count: T), count: MAX_PLAYOUT_NUM)  // 各プレイアウトでの各ターンでのキャンディの位置リスト

// 同じseedを使う。C++版のmt19937とは乱数列が異なる。
nonisolated(unsafe) var rng = mt19937_64(seed: 0)

// 2次元座標 (y, x) を1次元インデックスに変換する。
func calcIndex(_ y: Int, _ x: Int) -> Int {
  return y * N + x
}

// 座標 (y, x) が N×N グリッド内かどうかを返す。
func inGrid(_ y: Int, _ x: Int) -> Bool {
  return 0 <= y && y < N && 0 <= x && x < N
}

// 標準入力から情報を読み込む。
func input() {
  for i in 0..<T {
    f[i] = Int.stdin
  }
}

// 解を出力する
func output(_ action: Int) {
  print(dirs[action])
  fflush(nil)
}

struct State {
  var evaluated_score_ = 0  // 探索上で評価したスコア
  var grid_ = [Int](repeating: 0, count: BOARD_SIZE)  // 盤面
  var t_ = 0  // 現在のターン

  // 終了判定
  func isDone() -> Bool {
    return t_ >= T
  }

  // 終了まで進め、そのときのスコアを返す
  mutating func playout(_ playout_count: Int) -> Int {
    while !isDone() {
      var dir = 0
      if t_ == T - 1 {
        dir = FORWARD
      } else {
        let candy = f[t_]
        let next_candy = f[t_ + 1]
        if next_candy == STRAWBERRY {
          dir = FORWARD
        } else if candy == STRAWBERRY {
          dir = BACKWARD
        } else if next_candy == WATERMELON {
          dir = LEFT
        } else if next_candy == PUMPKIN {
          dir = RIGHT
        }
      }
      update(dir, p_for_playout_t[playout_count][t_])
    }
    return getScore()
  }

  // 指定したactionで状態を1手進め、評価する
  mutating func advance(_ action: Int, _ p: Int) {
    update(action, p)
    var total_score = 0
    for i in 0..<MAX_PLAYOUT_NUM {
      var playout_state = self
      total_score += playout_state.playout(i)
    }
    evaluated_score_ = total_score
  }

  // 現在の状況で可能な操作を全て取得する
  func legalActions() -> [Int] {
    var legal_actions: [Int] = []
    for dir in 0..<4 {
      legal_actions.append(dir)
    }
    return legal_actions
  }

  // 方向 dir と落ちる位置 p で1ターンだけ盤面を更新する。
  mutating func update(_ dir: Int, _ p: Int) {
    let candy_index = getCandyIndex(p)
    let candy = f[t_]

    grid_[candy_index] = candy

    switch dir
    {
    case FORWARD:
      for x in 0..<N {
        var target_index = calcIndex(0, x)

        for y in 0..<N {
          let index = calcIndex(y, x)
          if grid_[index] != EMPTY {
            grid_.swapAt(target_index, index)
            target_index += N
          }
        }
      }
      break
    case RIGHT:
      for y in 0..<N {
        var target_index = calcIndex(y, N - 1)

        for x in stride(from: N - 1, through: 0, by: -1) {
          let index = calcIndex(y, x)
          if grid_[index] != EMPTY {
            grid_.swapAt(target_index, index)
            target_index -= 1
          }
        }
      }
      break
    case BACKWARD:
      for x in 0..<N {
        var target_index = calcIndex(N - 1, x)

        for y in stride(from: N - 1, through: 0, by: -1) {
          let index = calcIndex(y, x)
          if grid_[index] != EMPTY {
            grid_.swapAt(target_index, index)
            target_index -= N
          }
        }
      }
      break
    case LEFT:
      for y in 0..<N {
        var target_index = calcIndex(y, 0)

        for x in 0..<N {
          let index = calcIndex(y, x)
          if grid_[index] != EMPTY {
            grid_.swapAt(target_index, index)
            target_index += 1
          }
        }
      }
      break
    default: break
    }

    t_ += 1
  }

  // 空きマスを上から左へ数えて p 番目のマスのインデックスを返す。
  func getCandyIndex(_ p: Int) -> Int {
    var count = 0
    for y in 0..<N {
      for x in 0..<N {
        let index = calcIndex(y, x)
        if grid_[index] == EMPTY {
          count += 1
        }

        if count == p {
          return index
        }
      }
    }
    return -1
  }

  // 同色連結成分のサイズの二乗の和をスコアとして計算する。
  func getScore() -> Int {
    var score = 0
    var checked = [Bool](repeating: false, count: BOARD_SIZE)
    var q = Deque<Int>()

    for y in 0..<N {
      for x in 0..<N {
        let index = calcIndex(y, x)
        let candy = grid_[index]
        if candy == EMPTY || checked[index] {
          continue
        }

        checked[index] = true
        q.append(index)
        var connected_count = 0

        while !q.isEmpty {
          let now_index = q.first!
          q.removeFirst()
          connected_count += 1

          let now_y = now_index / N
          let now_x = now_index % N
          for dir in 0..<4 {
            let next_y = now_y + dy[dir]
            let next_x = now_x + dx[dir]
            if !inGrid(next_y, next_x) {
              continue
            }

            let next_index = calcIndex(next_y, next_x)
            if checked[next_index] || grid_[next_index] != candy {
              continue
            }

            checked[next_index] = true
            q.append(next_index)
          }
        }

        score += connected_count * connected_count
      }
    }

    return score
  }
}

// 各プレイアウト・各ターンで使うpを乱数で事前に生成する。
func setupP() {
  for i in 0..<MAX_PLAYOUT_NUM {
    for turn in 0..<T {
      let remain = T - turn
      let dist = 1...remain
      p_for_playout_t[i][turn] = Int.random(in: dist, using: &rng)
    }
  }
}

// 入力と貪欲法による操作出力を交互に繰り返す
func greedy(_ state: State) {
  var now_state = state
  while !now_state.isDone() {
    var p = 0
    p = Int.stdin
    var max_score = 0
    var best_action = 0
    var best_state = now_state
    for action in now_state.legalActions() {
      var next_state = now_state
      next_state.advance(action, p)
      let score = next_state.evaluated_score_

      if max_score < score {
        max_score = score
        best_action = action
        best_state = next_state
      }
    }

    now_state = best_state
    output(best_action)
  }
}

func main() {
  input()
  setupP()
  var state = State()
  greedy(state)
}

main()
