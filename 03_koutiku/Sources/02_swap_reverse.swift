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

// このファイルは ahc_book_samples の 03_koutiku/src/02_swap_reverse.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation

let N = 30

nonisolated(unsafe) var b: [[Int]] = []

func input() {
  b = [[Int]](repeating: [], count: N)
  for x in 0..<N {
    b[x] = [Int](repeating: 0, count: x + 1)
    for y in stride(from: 0, through: x, by: 1) {
      b[x][y] = Int.stdin  // ボールの位置を入力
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
  var b_: [[Int]] = []  // ボール番号

  init() {
    b_ = b
  }

  mutating func swapBalls(_ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int) {
    let b1 = b_[x1][y1]
    let b2 = b_[x2][y2]
    b_[x1][y1] = b2
    b_[x2][y2] = b1
  }

  func canMoveLeft(_ x: Int, _ y: Int) -> Bool {
    return y > 0 && b_[x - 1][y - 1] > b_[x][y]
  }

  func canMoveRight(_ x: Int, _ y: Int) -> Bool {
    return y < x && b_[x - 1][y] > b_[x][y]
  }
}

// 操作列を決定する
func solve(_ state: State) -> [Action] {
  var best_actions: [Action] = []
  var now_state = state
  while true {
    var changed = false
    for x in stride(from: N - 1, through: 1, by: -1) {
      for y in stride(from: 0, through: x, by: 1) {
        if now_state.canMoveLeft(x, y) {
          now_state.swapBalls(x, y, x - 1, y - 1)
          best_actions.append(Action(x, y, x - 1, y - 1))
          changed = true
        }
        if now_state.canMoveRight(x, y) {
          now_state.swapBalls(x, y, x - 1, y)
          best_actions.append(Action(x, y, x - 1, y))
          changed = true
        }
      }
    }

    if !changed {
      break
    }
  }
  return best_actions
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
  let state = State()
  let answer = solve(state)
  FileHandle.standardError.write(Data("action count: \(answer.count)\n".utf8))
  output(answer)
}

main()
