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
// このファイルは ahc_book_samples の 06_bayes/src/04_double_kalman.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra

import AcFoundation
import Collections
import Foundation

// lib/constants.hpp — 定数をまとめたコード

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

// lib/path_graph.hpp — グラフを管理するクラス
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

// lib/edge_mapping.hpp
struct EdgeMapping {
  var edge_to_segment = Array(repeating: 0, count: NUM_EDGES)
  var edge_to_bin = Array(repeating: 0, count: NUM_EDGES)
  var edge_to_var = Array(repeating: 0, count: NUM_EDGES)
  var var_to_edge = Array(repeating: 0, count: NUM_EDGES)
}
func buildEdgeMapping() -> EdgeMapping {
  var mapping = EdgeMapping()
  for y in 0..<GRID_SIZE {
    for x in 0..<(GRID_SIZE - 1) {
      let edge = y * (GRID_SIZE - 1) + x
      let segment = y
      let bin = x
      let var_index = segment * SEGMENT_LENGTH + bin
      mapping.edge_to_segment[edge] = segment
      mapping.edge_to_bin[edge] = bin
      mapping.edge_to_var[edge] = var_index
      mapping.var_to_edge[var_index] = edge
    }
  }
  for y in 0..<(GRID_SIZE - 1) {
    for x in 0..<GRID_SIZE {
      let edge = HORIZONTAL_EDGE_COUNT + y * GRID_SIZE + x
      let segment = GRID_SIZE + x
      let bin = y
      let var_index = segment * SEGMENT_LENGTH + bin
      mapping.edge_to_segment[edge] = segment
      mapping.edge_to_bin[edge] = bin
      mapping.edge_to_var[edge] = var_index
      mapping.var_to_edge[var_index] = edge
    }
  }
  return mapping
}
let EDGE_MAPPING = buildEdgeMapping()
struct PathEdge {
  var segment_index: Int
  var bin_index: Int
  var var_index: Int
}
func getPathEdge(_ edge_index: Int) -> PathEdge {
  PathEdge(
    segment_index: EDGE_MAPPING.edge_to_segment[edge_index],
    bin_index: EDGE_MAPPING.edge_to_bin[edge_index],
    var_index: EDGE_MAPPING.edge_to_var[edge_index])
}
func buildPathEdges(_ edge_indices: [Int]) -> [PathEdge] {
  var path_edges: [PathEdge] = []
  path_edges.reserveCapacity(edge_indices.count)
  for edge_index in edge_indices { path_edges.append(getPathEdge(edge_index)) }
  return path_edges
}

// lib/kalman.hpp — カルマンフィルタの状態を管理するクラス
typealias PriorSegmentCovariance = [[Double]]

/// ***********************************************************************
///  * 04_double_kalman.cpp から必要:
///  * M=1 を仮定した事前共分散を生成する。
///  ************************************************************************
func getPriorSegmentCovarianceModel1() -> PriorSegmentCovariance {
  var covariance = Array(
    repeating: Array(repeating: 0.0, count: SEGMENT_LENGTH), count: SEGMENT_LENGTH)
  for i in 0..<SEGMENT_LENGTH {
    for j in 0..<SEGMENT_LENGTH {
      if i == j {
        covariance[i][j] = E_VAR_H_GIVEN_D + E_VAR_DELTA_GIVEN_D
      } else {
        covariance[i][j] = E_VAR_H_GIVEN_D
      }
    }
  }
  return covariance
}
/// ***********************************************************************
///  * 03_single_kalman.cpp から必要:
///  * M=2 を仮定した事前共分散を生成する。
///  ************************************************************************
func getPriorSegmentCovarianceModel2() -> PriorSegmentCovariance {
  var covariance = Array(
    repeating: Array(repeating: 0.0, count: SEGMENT_LENGTH), count: SEGMENT_LENGTH)
  for i in 0..<SEGMENT_LENGTH {
    for j in 0..<SEGMENT_LENGTH {
      if i == j {
        covariance[i][j] = E_VAR_H_GIVEN_D + E_VAR_DELTA_GIVEN_D
      } else {
        covariance[i][j] = E_VAR_H_GIVEN_D * (1.0 - abs(Double(i) - Double(j)) / 28.0)
      }
    }
  }
  return covariance
}
/// ***********************************************************************
///  * 03_single_kalman.cpp から必要:
///  * 全辺の事前平均を同一値で初期化する。
///  ************************************************************************
func getPriorMean() -> [Double] { Array(repeating: INITIAL_EDGE_COST, count: NUM_EDGES) }

struct KalmanState {
  var n: Int  // 潜在状態ベクトルの次元（ここでは辺の数）
  var mu: [Double]  // 各変数（var_index順）の事後平均。
  var diag: [Double]  // 事後共分散の対角成分（各変数の分散）。
  var base_covariance: PriorSegmentCovariance  // 更新時に使うセグメント単位の事前共分散ブロック。
  var c: [[Double]]  // 低ランク（rank-1）共分散更新で保存する c_t ベクトル群。
  var minus_inv_sigmas: [Double]  // 各時刻の -1 / sigma_bb_t。
  var t: Int  // これまでに処理した観測回数。
  var log_likelihood: Double  // 04_double_kalman.cpp から必要: モデル比較用の累積対数尤度。

  init(_ initial_mean_edge_order: [Double], _ prior_segment_covariance: PriorSegmentCovariance) {
    n = NUM_EDGES
    mu = Array(repeating: 0, count: NUM_EDGES)
    diag = Array(repeating: 0, count: NUM_EDGES)
    base_covariance = prior_segment_covariance
    c = Array(repeating: Array(repeating: 0, count: NUM_EDGES), count: TOTAL_QUERIES)
    minus_inv_sigmas = Array(repeating: 0, count: TOTAL_QUERIES)
    t = 0
    log_likelihood = 0.0
    // 初期事後平均を初期辺長ベクトルから設定
    for edge in 0..<NUM_EDGES {
      let var_index = EDGE_MAPPING.edge_to_var[edge]
      mu[var_index] = initial_mean_edge_order[edge]
    }
    // 初期事後共分散をセグメント単位の事前共分散ブロックから設定
    for segment in 0..<SEGMENT_COUNT {
      let offset = segment * SEGMENT_LENGTH
      for bin in 0..<SEGMENT_LENGTH { diag[offset + bin] = base_covariance[bin][bin] }
    }
  }

  mutating func observe(_ path_edges: [PathEdge], _ observed_cost: Double) {
    // 経路上の事後平均を計算しつつ、c_t の P_base * b_t 相当を計算
    for i in c[t].indices { c[t][i] = 0.0 }
    var mu_b_t = 0.0
    for path_edge in path_edges {
      let segment = path_edge.segment_index
      let bin = path_edge.bin_index
      let var_index = path_edge.var_index
      mu_b_t += mu[var_index]
      let segment_offset = segment * SEGMENT_LENGTH
      for row in 0..<SEGMENT_LENGTH { c[t][segment_offset + row] += base_covariance[row][bin] }
    }
    // この時点でc_tはP_base * b_t 相当の値になっている
    // ここにΣ_{r=1}^{t-1} (-1 / sigma_bb_r) * c_r * (c_r^T b_t) 相当を足し込む
    for rank in 0..<t {
      let c_r = c[rank]
      let minus_inv_sigma_r = minus_inv_sigmas[rank]
      var c_r_dot_b_t = 0.0
      for path_edge in path_edges { c_r_dot_b_t += c_r[path_edge.var_index] }
      let scale = minus_inv_sigma_r * c_r_dot_b_t
      if scale == 0.0 { continue }
      for i in 0..<n { c[t][i] += scale * c_r[i] }
    }
    // sigma_bb_t の計算に使う b_t^T c_t を経路上の c_t 成分の和として計算
    var s_t = 0.0
    for path_edge in path_edges { s_t += c[t][path_edge.var_index] }
    var sigma_bb_t =
      (1.0 + MULTIPLICATIVE_NOISE_VARIANCE) * s_t + MULTIPLICATIVE_NOISE_VARIANCE * mu_b_t * mu_b_t
      + ROUNDING_NOISE_VARIANCE
    // sigma_bb_t は正の値になるようにする
    sigma_bb_t = max(sigma_bb_t, 1e-6)
    let z_t_minus_mu_b_t = observed_cost - mu_b_t
    let inv_sigma_bb_t = 1.0 / sigma_bb_t
    // 平均と分散を更新
    for i in 0..<n {
      let c_t_i = c[t][i]
      mu[i] += c_t_i * inv_sigma_bb_t * z_t_minus_mu_b_t
      diag[i] -= c_t_i * inv_sigma_bb_t * c_t_i
    }
    // 次の更新で使う -1 / sigma_bb_t を保存
    minus_inv_sigmas[t] = -inv_sigma_bb_t
    // 観測回数をインクリメント
    t += 1
    // 対数尤度を更新 04_double_kalman.cpp から必要: モデル比較用の累積対数尤度。
    log_likelihood +=
      -0.5 * log(2.0 * Double.pi * sigma_bb_t) - z_t_minus_mu_b_t * z_t_minus_mu_b_t
      / (2.0 * sigma_bb_t)
  }
  func edgeMean(_ edge_index: Int) -> Double { mu[getPathEdge(edge_index).var_index] }
  func edgeVariance(_ edge_index: Int) -> Double {
    max(0.0, diag[getPathEdge(edge_index).var_index])
  }
  /*************************************************************************
   * 05_kalman_mcmc.cpp から必要:
   * MCMC 観測ノイズ近似のために、経路上の事後平均和を返す。
   *************************************************************************/
  func pathMeanSum(_ path_edges: [PathEdge]) -> Double {
    var sum_mu = 0.0
    for path_edge in path_edges { sum_mu += mu[path_edge.var_index] }
    return sum_mu
  }
}

// 進捗に応じて、序盤は急減し終盤は緩やかに減少する補間値を返す
func exponentialDecrease(_ start: Double, _ end: Double, _ progress: Double) -> Double {
  return pow(start, 1.0 - progress) * pow(end, progress)
}

func main() {
  var graph = Graph(GRID_SIZE)

  // M=1に対応した多変量正規分布に近似したモデルを初期化
  var kalman_state1 = KalmanState(getPriorMean(), getPriorSegmentCovarianceModel1())
  // M=2に対応した多変量正規分布に近似したモデルを初期化
  var kalman_state2 = KalmanState(getPriorMean(), getPriorSegmentCovarianceModel2())

  for i in 0..<TOTAL_QUERIES {
    let si = Int.stdin
    let sj = Int.stdin
    let ti = Int.stdin
    let tj = Int.stdin
    let vs = si * GRID_SIZE + sj
    let vg = ti * GRID_SIZE + tj

    let is_model2 =
      kalman_state2.log_likelihood >= kalman_state1.log_likelihood

    let progress = Double(i) / Double(TOTAL_QUERIES - 1)
    let lcb_value = exponentialDecrease(LCB_START, LCB_END, progress)
    var mixed_cost = Array(repeating: 0.0, count: NUM_EDGES)
    let kalman = is_model2 ? kalman_state2 : kalman_state1
    for edge_index in 0..<NUM_EDGES {
      let kalman_mean = kalman.edgeMean(edge_index)
      let kalman_variance = kalman.edgeVariance(edge_index)
      mixed_cost[edge_index] =
        max(0.0, kalman_mean - lcb_value * sqrt(kalman_variance))
    }
    graph.setCost(mixed_cost)

    let (vpath, epath) = graph.findShortestPath(vs, vg)
    let path_edges = buildPathEdges(epath)
    output(vpath)

    let observed_distance = Double.stdin

    // 観測値を元に事後分布を更新
    kalman_state1.observe(path_edges, observed_distance)
    kalman_state2.observe(path_edges, observed_distance)
  }
  return
}

main()
