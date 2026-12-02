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

// このファイルは ahc_book_samples の 04_local/src/03_dfs.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation

let H = 50  // 盤面の縦方向の大きさ
let W = 50  // 盤面の横方向の大きさ
let TILE_N = H * W  // 多めに見積もったタイルの総数
nonisolated(unsafe) var first_coord = 0  // 高橋くんの初期位置:(y,x)はy*W+xとして表現する
nonisolated(unsafe) var tiles = [Int](repeating: 0, count: H * W)  // tiles[coord1]とtiles[coord2]が同じなら同じタイル
nonisolated(unsafe) var points = [Int](repeating: 0, count: H * W)  // tiles[coord]を訪れた場合の得点
nonisolated(unsafe) var next_coords = [[Int]](repeating: [], count: H * W)  // next_coords[coord]=coordの隣のリスト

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
nonisolated(unsafe) var timer = Timer()

// 入力を受け取る
func input() {
  var sy = 0
  var sx = 0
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

func preprocess() {
  // 各座標から行ける場所(盤面の枠内かつタイルが異なる)をメモしておく
  let dy = [1, 0, -1, 0]
  let dx = [0, 1, 0, -1]
  for y in 0..<H {
    for x in 0..<W {
      let coord = y * W + x
      for d in 0..<4 {
        let ty = y + dy[d]
        let tx = x + dx[d]
        if ty >= 0 && ty < H && tx >= 0 && tx < W {
          let tcoord = ty * W + tx
          if tiles[coord] != tiles[tcoord] {
            next_coords[coord].append(tcoord)
          }
        }
      }
    }
  }
}

// 始点を指定して探索するクラス
struct DfsSolver {
  // visiteds_[tile]はtileが踏まれたかどうかを表す
  var visiteds_ = [Bool](repeating: false, count: TILE_N)
  var path_: [Int] = []  // coordのリスト。今探索中のパス
  var best_path_: [Int] = []  // coordのリスト。今のところ一番いいパス
  var best_score_ = 0  // 今のところ一番いいスコア
  var score_ = 0  // 今探索中のパスのスコア
  var end_time: Double = 1.9

  // dfsを開始する。dfsは再帰で実装するので開始する関数が必要
  mutating func start() {
    best_path_.removeAll(keepingCapacity: true)
    score_ = 0
    for i in visiteds_.indices { visiteds_[i] = false }
    path_.removeAll(keepingCapacity: true)
    dfs(first_coord)
  }

  // 座標coordを始点とした探索
  mutating func dfs(_ coord: Int) {
    // 制限時間になったら終了
    if timer.getTime() > end_time {
      return
    }
    path_.append(coord)  // 座標をパスに追加
    score_ += points[coord]  // 座標を踏んだことで得られるポイントをスコアに加算
    visiteds_[tiles[coord]] = true  // 座標に紐づくタイルを訪問済みとして記録

    // 今のスコアが今までの最高スコアより高い場合、最高スコアとパスを更新
    if best_score_ < score_ {
      best_score_ = score_
      best_path_ = path_
    }

    // 未訪問で隣接している座標のリストを取得する
    var legal_next_coords: [Int] = []
    // next_coordsはあらかじめ計算しておいたcoordの隣の座標のリスト
    for next_coord in next_coords[coord] {
      if !visiteds_[tiles[next_coord]] {
        legal_next_coords.append(next_coord)
      }
    }

    // 未訪問で隣接している座標を探索
    for next_coord in legal_next_coords {
      dfs(next_coord)
    }

    // 探索が終わった座標に関する情報を巻き戻す
    path_.removeLast()  // 座標をパスから削除
    score_ -= points[coord]  // 座標を踏んだことで得られるポイントをスコアから減算
    visiteds_[tiles[coord]] = false  // 座標に紐づくタイルを訪問済みとして記録から解除
  }
}

// 解を出力する
func output(_ now_path: [Int]) {
  // now_pathは座標のリストになっているため、移動方向に直して出力する
  var res = ""
  for i in 0..<now_path.count - 1 {
    let diff = now_path[i + 1] - now_path[i]
    if diff == 1 {
      res.append("R")
    } else if diff == -1 {
      res.append("L")
    } else if diff == W {
      res.append("D")
    } else if diff == -W {
      res.append("U")
    }
  }
  print(res)
}

func main() {
  timer.reset()
  input()
  // 前計算などの準備
  preprocess()
  var dfs_solver = DfsSolver()
  dfs_solver.start()
  var best_path = dfs_solver.best_path_
  FileHandle.standardError.write(Data("visited tiles count: \(best_path.count)\n".utf8))
  output(best_path)
}

main()
