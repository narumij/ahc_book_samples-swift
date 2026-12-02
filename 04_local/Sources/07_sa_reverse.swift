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

// このファイルは ahc_book_samples の 04_local/src/07_sa_reverse.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation
import MT19937

let H = 50  // 盤面の縦方向の大きさ
let W = 50  // 盤面の横方向の大きさ
let TILE_N = H * W  // 多めに見積もったタイルの総数
nonisolated(unsafe) var first_coord = 0  // 高橋くんの初期位置:(y,x)はy*W+xとして表現する
nonisolated(unsafe) var tiles = [Int](repeating: 0, count: H * W)  // tiles[coord1]とtiles[coord2]が同じなら同じタイル
nonisolated(unsafe) var points = [Int](repeating: 0, count: H * W)  // tiles[coord]を訪れた場合の得点
nonisolated(unsafe) var next_coords = [[Int]](repeating: [], count: H * W)  // next_coords[coord]=coordの隣のリスト
// 同じseedを使う。C++版のmt19937とは乱数列が異なる。
nonisolated(unsafe) var rng = mt19937_64(seed: 0)
let di_double = 0.0000001..<1.0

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

// startからendまでの範囲でprogressに応じ、最初に急激に減少、その後緩やかに減少した値をとる
func exponentialDecrease(_ start: Double, _ end: Double, _ progress: Double) -> Double {
  return pow(start, 1.0 - progress) * pow(end, progress)
}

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
  var remaining_search_cnt_ = 0  // 残り探索回数

  // dfsを開始する。dfsは再帰で実装するので開始する関数が必要
  mutating func start() {
    best_path_.removeAll(keepingCapacity: true)
    score_ = 0
    for i in visiteds_.indices { visiteds_[i] = false }
    path_.removeAll(keepingCapacity: true)
    remaining_search_cnt_ = 4000
    dfs(first_coord)
  }

  // 座標coordを始点とした探索
  mutating func dfs(_ coord: Int) {
    if remaining_search_cnt_ <= 0 {
      return
    }
    remaining_search_cnt_ -= 1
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
    for next_coord in next_coords[coord] {
      if !visiteds_[tiles[next_coord]] {
        legal_next_coords.append(next_coord)
      }
    }
    // 未訪問で隣接している座標を探索
    for next_coord in legal_next_coords {
      if !visiteds_[tiles[next_coord]] {
        dfs(next_coord)
      }
    }

    // 探索が終わった座標に関する情報を巻き戻す
    path_.removeLast()  // 座標をパスから削除
    score_ -= points[coord]  // 座標を踏んだことで得られるポイントをスコアから減算
    visiteds_[tiles[coord]] = false  // 座標に紐づくタイルを訪問済みとして記録から解除
  }
}

// 始点と終点を指定して問題の一部を探索するクラス
// 近傍計算に使う
struct DfsPartSolver {
  // visiteds_[tile]はtileが踏まれたかどうかを表す
  var visiteds_ = [Bool](repeating: false, count: TILE_N)
  var path_: [Int] = []  // coordのリスト。今探索中のパス
  var best_path_: [Int] = []  // coordのリスト。今のところ一番いいパス
  var best_score_ = 0  // 今のところ一番いいスコア
  var score_ = 0  // 今探索中のパスのスコア
  var remaining_search_cnt_ = 0  // 残り探索回数
  var next_score_min_threshold_ = 0  // 遷移に必要な閾値
  var goal_ = 0  // 目標地点

  // dfsを開始する。dfsは再帰で実装するので開始する関数が必要
  // DfsSolverのstartとは以下の点で異なる
  //  始点、終点を指定する
  //  注目しない部分はタイルが踏まれているものとして初期化する
  mutating func start(
    _ start: Int, _ goal: Int, _ visiteds: [Bool], _ remaining_search_cnt: Int,
    _ next_score_min_threshold: Int
  ) {
    goal_ = goal
    best_path_.removeAll(keepingCapacity: true)
    best_score_ = 0
    score_ = 0
    visiteds_ = visiteds
    path_.removeAll(keepingCapacity: true)
    remaining_search_cnt_ = remaining_search_cnt
    next_score_min_threshold_ = next_score_min_threshold
    dfs(start, true)
  }

  // coordを始点としてgoal_を終点とした探索
  mutating func dfs(_ coord: Int, _ is_start: Bool = false) {
    if remaining_search_cnt_ <= 0 {
      return
    }
    remaining_search_cnt_ -= 1
    // 始点は追加経路に含めない
    if !is_start {
      path_.append(coord)
      score_ += points[coord]
      visiteds_[tiles[coord]] = true
    }
    if coord != goal_ {
      var legal_next_coords: [Int] = []
      for next_coord in next_coords[coord] {
        if !visiteds_[tiles[next_coord]] {
          legal_next_coords.append(next_coord)
        } else if next_coord == goal_ {
          // goalにたどり着いた時点で遷移可能なスコアになっていれば探索を終了
          if score_ > next_score_min_threshold_ {
            best_score_ = score_
            best_path_ = path_
            remaining_search_cnt_ = 0
            return
          }
        }
      }
      legal_next_coords.shuffle(using: &rng)
      for next_coord in legal_next_coords {
        if !visiteds_[tiles[next_coord]] {
          dfs(next_coord)
          if remaining_search_cnt_ == 0 {
            return
          }
        }
      }
    }
    // 始点はパスに積んでいないので、始点以外のみ巻き戻す
    if !is_start {
      path_.removeLast()  // 座標をパスから削除
      score_ -= points[coord]  // 座標を踏んだことで得られるポイントをスコアから減算
      visiteds_[tiles[coord]] = false  // 座標に紐づくタイルを訪問済みとして記録から解除
    }
  }
}

struct LocalSearchSolver {
  var best_path_: [Int] = []  // coordのリスト。今までに遷移してきた現在のパス

  init(_ now_path: [Int]) { best_path_ = now_path }

  // now_pathのstart_path_idからend_path_idの間にupdate_pathで置き換えたパスを生成
  func getInsertedPath(
    _ now_path: [Int], _ start_path_id: Int, _ end_path_id: Int, _ update_path: [Int],
    _ is_reverse: Bool = false
  ) -> [Int] {
    // 今回生成した部分パスを挿入した全体パスを生成
    var inserted_path: [Int] = []
    for i in stride(from: 0, through: start_path_id, by: 1) {
      inserted_path.append(now_path[i])
    }

    for i in 0..<update_path.count {
      let index = is_reverse ? update_path.count - 1 - i : i
      inserted_path.append(update_path[index])
    }

    for i in end_path_id..<now_path.count {
      inserted_path.append(now_path[i])
    }
    return inserted_path
  }

  mutating func simulatedAnnealing() {
    let start_temperature: Double = 500
    let end_temperature: Double = 10
    let end_time: Double = 1.9

    var now_path_ = best_path_
    var now_visiteds = [Bool](repeating: false, count: TILE_N)
    var dfs_part_solver = DfsPartSolver()
    var now_score_total = 0
    for i in 0..<now_path_.count {
      now_visiteds[tiles[now_path_[i]]] = true
      now_score_total += points[now_path_[i]]
    }
    var best_score = now_score_total

    while true {
      let elapsed_time: Double = timer.getTime()
      if elapsed_time > end_time {
        break
      }

      let temperature: Double = exponentialDecrease(
        start_temperature, end_temperature, elapsed_time / end_time)
      let min_delete_path_length = 2
      let max_delete_path_length = max(
        Int(Double(now_path_.count) * 0.05),
        min_delete_path_length)

      let di_delete = min_delete_path_length...max_delete_path_length
      let delete_path_length = Int.random(in: di_delete, using: &rng)
      let di_start = 0...(now_path_.count - 1 - delete_path_length)
      let start_path_id = Int.random(in: di_start, using: &rng)
      let end_path_id = start_path_id + delete_path_length

      var next_visiteds = now_visiteds
      // 探索するパスの長さよりちょっと多いぐらいの探索をする
      let remaining_search_cnt = 4 * delete_path_length

      // start_path_idとend_path_idの間のパスを削り、
      // 削った部分のスコアをメモする
      var now_score = 0
      for i in stride(from: start_path_id + 1, through: end_path_id - 1, by: 1) {
        now_score += points[now_path_[i]]
        next_visiteds[tiles[now_path_[i]]] = false
      }
      let diff_threshold: Double = temperature * log(Double.random(in: di_double, using: &rng))
      let next_score_min_threshold = Int(Double(now_score) + diff_threshold)
      // 50%の確率で逆順探索する
      let di_coin = 0...1
      let coin = Int.random(in: di_coin, using: &rng)
      if coin == 0 {
        dfs_part_solver.start(
          now_path_[start_path_id], now_path_[end_path_id],
          next_visiteds, remaining_search_cnt,
          next_score_min_threshold)
        let next_score = dfs_part_solver.best_score_
        let diff = next_score - now_score
        if dfs_part_solver.best_path_.count > 0 && Double(diff) > diff_threshold {
          // visitedsの更新
          now_visiteds = dfs_part_solver.visiteds_

          now_path_ = getInsertedPath(
            now_path_, start_path_id, end_path_id, dfs_part_solver.best_path_)
          now_score_total += diff
          if best_score < now_score_total {
            best_score = now_score_total
            best_path_ = now_path_
          }
        }
      } else {
        dfs_part_solver.start(
          now_path_[end_path_id], now_path_[start_path_id],
          next_visiteds, remaining_search_cnt,
          next_score_min_threshold)

        let next_score = dfs_part_solver.best_score_
        let diff = next_score - now_score
        if dfs_part_solver.best_path_.count > 0 && Double(diff) > diff_threshold {
          // visitedsの更新
          now_visiteds = dfs_part_solver.visiteds_

          now_path_ = getInsertedPath(
            now_path_,
            start_path_id,
            end_path_id,
            dfs_part_solver.best_path_,
            true)

          now_score_total += diff
          if best_score < now_score_total {
            best_score = now_score_total
            best_path_ = now_path_
          }
        }
      }
    }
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
  var now_path_ = dfs_solver.best_path_
  var solver = LocalSearchSolver(now_path_)
  solver.simulatedAnnealing()
  var best_path = solver.best_path_
  FileHandle.standardError.write(Data("visited tiles count: \(best_path.count)\n".utf8))
  output(best_path)
}

main()
