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

// このファイルは ahc_book_samples の 04_local/src/02_beam.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation

let H = 50  // 盤面の縦方向の大きさ
let W = 50  // 盤面の横方向の大きさ
let TILE_N = H * W  // 多めに見積もったタイルの総数
nonisolated(unsafe) var sy = 0
nonisolated(unsafe) var sx = 0
nonisolated(unsafe) var first_coord = 0  // 高橋くんの初期位置:(y,x)はy*W+xとして表現する
nonisolated(unsafe) var tiles = [Int](repeating: 0, count: H * W)  // tiles[coord1]とtiles[coord2]が同じなら同じタイル
nonisolated(unsafe) var points = [Int](repeating: 0, count: H * W)  // tiles[coord]を訪れた場合の得点
let dy = [1, 0, -1, 0]
let dx = [0, 1, 0, -1]
let dirs: [Character] = ["D", "R", "U", "L"]
let INF = 10_000_000  // あり得ないぐらい大きなスコアの例を用意しておく

// 入力を受け取る
func input() {
  sy = Int.stdin
  sx = Int.stdin
  first_coord = sy * W + sx
  for y in 0..<H {
    for x in 0..<W {
      tiles[y * W + x] = Int.stdin
    }
  }
  for y in 0..<H {
    for x in 0..<W {
      points[y * W + x] = Int.stdin
    }
  }
}

struct State {
  var evaluated_score_ = 0  // 探索上で評価したスコア
  var actions_: [Int] = []
  var y = 0
  var x = 0
  // visiteds_[tile]はtileが踏まれたかどうかを表す
  var visiteds_ = [Bool](repeating: false, count: TILE_N)
  init() {
    y = sy
    x = sx
    evaluated_score_ = 0
    for i in visiteds_.indices { visiteds_[i] = false }
    visiteds_[tiles[first_coord]] = true
  }

  // 終了判定
  func isDone() -> Bool {
    let action = legalActions()
    return action.count == 0
  }

  // 指定したactionで状態を1手進め、評価する
  mutating func advance(_ action: Int) {

    y += dy[action]
    x += dx[action]
    let next_coord = y * W + x
    visiteds_[tiles[next_coord]] = true
    evaluated_score_ += points[next_coord]
  }

  // 現在の状況で可能な操作を全て取得する
  func legalActions() -> [Int] {
    var legal_actions: [Int] = []
    for d in 0..<4 {
      let ty = y + dy[d]
      let tx = x + dx[d]
      if ty >= 0 && ty < H && tx >= 0 && tx < W {
        let next_y = ty
        let next_x = tx
        let next_coord = next_y * W + next_x
        if !visiteds_[tiles[next_coord]] {
          legal_actions.append(d)
        }
      }
    }
    return legal_actions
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

    if now_beam.count == 0 {
      break
    }
    if best_state.evaluated_score_ < now_beam[0].evaluated_score_ {
      best_state = now_beam[0]
    }
  }
  return best_state.actions_
}

// 解を出力する
func output(_ actions: [Int]) {
  for action in actions {
    print(dirs[action], terminator: "")
  }
  print()
}

func main() {
  input()
  var state = State()
  var actions = beamSearch(state, 1000)
  var visited_tiles_count = actions.count + 1  // 初期位置を含む
  FileHandle.standardError.write(Data("visited tiles count: \(visited_tiles_count)\n".utf8))
  output(actions)
}

main()
