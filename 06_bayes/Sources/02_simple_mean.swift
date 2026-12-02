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
// このファイルは ahc_book_samples の 06_bayes/src/02_simple_mean.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra

import AcFoundation
import Collections
import Foundation

// lib/constants.hpp

/// ***********************************************************************
///  * 01_dijkstra.cpp から必要:
///  * グリッドサイズ・クエリ数・辺の添字付けに使う基本定数。
///  ************************************************************************
let GRID_SIZE: Int = 30
let TOTAL_QUERIES: Int = 1000
let SEGMENT_COUNT: Int = 2 * GRID_SIZE
let SEGMENT_LENGTH: Int = GRID_SIZE - 1
let NUM_EDGES: Int = SEGMENT_COUNT * SEGMENT_LENGTH
let HORIZONTAL_EDGE_COUNT: Int = GRID_SIZE * (GRID_SIZE - 1)
let MIN_EDGE_COST: Double = 1000.0
let MAX_EDGE_COST: Double = 9000.0
let INITIAL_EDGE_COST: Double = (MIN_EDGE_COST + MAX_EDGE_COST) / 2.0

/*************************************************************************
 * 02_simple_mean.cpp からの追加定数はなし
 *************************************************************************/

/// ***********************************************************************
///  * 03_single_kalman.cpp から必要:
///  * LCB探索・初期事前分布・観測ノイズ近似に使う定数。
///  ************************************************************************
let LCB_START: Double = 1.5  // ハイパーパラメータ
let LCB_END: Double = 0.1  // ハイパーパラメータ

// 事前分散/共分散の近似:
// 生成モデルを D ~ U(100,2000), H|D ~ U(1000 + D, 9000 - D),
// δ|D ~ U(-D, D), h = H + δ とおく。
// 一様分布の分散 Var(U(a,b)) = (b-a)^2 / 12 を使うと、
// E[Var(H|D)] = E[(8000 - 2D)^2 / 12] = 3001111.111...
// E[Var(δ|D)] = E[(2D)^2 / 12] = E[D^2 / 3] = 467777.778...
// よって 1辺の事前分散は
// Var(h) ≈ E[Var(H|D)] + E[Var(δ|D)] = 3468888.889...
// また同一セグメント内の別 bin は共通成分 H を共有する近似なので、
// Cov(h_i, h_j) ≈ E[Var(H|D)] = 3001111.111...
let E_VAR_H_GIVEN_D: Double = 3001111.1
let E_VAR_DELTA_GIVEN_D: Double = 467777.8

// 観測分散の近似:
// e を [0.9, 1.1] の一様分布とし、観測値 y = 四捨五入(a * e) を
// y ~= a + a * 微小ゆらぎ + 丸め誤差 とみなし、微小ゆらぎの分散を
// 0.2^2/12、丸め誤差の分散を 1/12 とする。
let MULTIPLICATIVE_NOISE_VARIANCE: Double = (0.2 * 0.2) / 12.0
let ROUNDING_NOISE_VARIANCE: Double = 1.0 / 12.0

/*************************************************************************
 * 04_double_kalman.cpp からの追加定数はなし
 *************************************************************************/

/// ***********************************************************************
///  * 05_kalman_mcmc.cpp から必要:
///  * MCMC の再サンプリング回数と分割初期値、およびサンプル分布の初期sigma。
///  ************************************************************************
let RESAMPLE_COUNT: Int = 6
let INITIAL_SPLIT_INDEX: Int = 14
let INITIAL_EDGE_SIGMA: Double = sqrt(E_VAR_H_GIVEN_D)

// lib/path_graph.hpp
func output(_ path: [Int]) {
  // pathは座標のリストになっているため、移動方向に直して出力する
  var res = ""
  for i in 0..<(path.count - 1) {
    let diff = path[i + 1] - path[i]
    if diff == 1 {
      res.append("R")
    } else if diff == -1 {
      res.append("L")
    } else if diff == GRID_SIZE {
      res.append("D")
    } else if diff == -GRID_SIZE {
      res.append("U")
    }
  }
  print(res)
  fflush(nil)
}

struct Edge {
  var st: Int
  var ed: Int
  var cost: Double
  init(_ st_: Int, _ ed_: Int, _ cost_: Double) {
    st = st_
    ed = ed_
    cost = cost_
  }
}

struct Graph {
  var V: Int  // 頂点数
  var E: Int  // 辺数
  var edges: [Edge] = []  // 辺のリスト
  var adj_list: [[Int]]  // 隣接リスト

  init(_ grid_size: Int) {
    V = grid_size * grid_size
    var st: [Int] = []
    var ed: [Int] = []
    for i in 0..<grid_size {
      for j in 0..<(grid_size - 1) {
        let v = i * grid_size + j
        let v2 = i * grid_size + (j + 1)
        st.append(v)
        ed.append(v2)
      }
    }
    for i in 0..<(grid_size - 1) {
      for j in 0..<grid_size {
        let v = i * grid_size + j
        let v2 = (i + 1) * grid_size + j
        st.append(v)
        ed.append(v2)
      }
    }
    E = st.count
    for i in 0..<E { edges.append(Edge(st[i], ed[i], 1.0)) }
    adj_list = Array(repeating: [], count: V)
    for i in 0..<E {
      adj_list[st[i]].append(i)
      adj_list[ed[i]].append(i)
    }
  }

  mutating func setCost(_ cost: [Double]) {
    for i in 0..<E { edges[i].cost = cost[i] }
  }

  func findShortestPath(_ start: Int, _ goal: Int) -> ([Int], [Int]) {
    let INFTY = Double.infinity
    var dist = Array(repeating: INFTY, count: V)
    var from_memo = Array(repeating: -1, count: V)
    // C++のpair<double, int>と同じ辞書式順序で比較する。
    struct State: Comparable {
      var distance: Double
      var vertex: Int
      static func < (a: Self, b: Self) -> Bool {
        a.distance != b.distance ? a.distance < b.distance : a.vertex < b.vertex
      }
    }
    var pq = Heap<State>()
    dist[start] = 0.0
    pq.insert(State(distance: 0.0, vertex: start))
    while let state = pq.popMin() {
      let new_dist = state.distance
      let v = state.vertex
      if new_dist > dist[v] { continue }
      if v == goal { break }
      for eid in adj_list[v] {
        let e = edges[eid]
        let v2 = e.st == v ? e.ed : e.st
        let cand_dist = new_dist + e.cost
        if cand_dist >= dist[v2] { continue }
        dist[v2] = cand_dist
        from_memo[v2] = eid
        pq.insert(State(distance: cand_dist, vertex: v2))
      }
    }
    var vpath = [goal]
    var epath: [Int] = []
    var now = goal
    while now != start {
      let eid = from_memo[now]
      let e = edges[eid]
      let prev = e.st == now ? e.ed : e.st
      vpath.append(prev)
      epath.append(eid)
      now = prev
    }
    vpath.reverse()
    epath.reverse()
    return (vpath, epath)
  }
}

func main() {
  var graph = Graph(GRID_SIZE)

  // 初期状態では全辺 5000 とみなす。
  var estimated_cost = Array(repeating: INITIAL_EDGE_COST, count: NUM_EDGES)
  var observed_count = Array(repeating: 0, count: NUM_EDGES)

  for i in 0..<TOTAL_QUERIES {
    let si = Int.stdin
    let sj = Int.stdin
    let ti = Int.stdin
    let tj = Int.stdin
    let vs = si * GRID_SIZE + sj
    let vg = ti * GRID_SIZE + tj

    graph.setCost(estimated_cost)
    let (vpath, epath) = graph.findShortestPath(vs, vg)
    output(vpath)

    let observed_distance = Double.stdin

    if epath.isEmpty { continue }

    // 観測経路長を辺数で割った値を「その経路の1辺あたり長さ」とみなす。
    let path_edge_mean =
      observed_distance / Double(epath.count)

    // 各通過辺について、現在観測した値と観測済み値の重み付き和を計算して更新する。
    for edge_index in epath {
      let now_weight = 1.0 / Double(observed_count[edge_index] + 1)

      estimated_cost[edge_index] =
        now_weight * path_edge_mean + (1 - now_weight) * estimated_cost[edge_index]
      observed_count[edge_index] += 1
    }
  }
  return
}

main()
