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
// このファイルは ahc_book_samples の 06_bayes/src/05_kalman_mcmc.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra

import AcFoundation
import Collections
import Foundation
import MT19937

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

// lib/matrix.hpp
// 原本で使う1×2・2×1・2×2行列を固定長で保持する。
// Swiftでは行・列をmatrix[y, x]で指定する。
struct Matrix {
  let H: Int
  let W: Int
  var data_: InlineArray<4, Double> = .init(repeating: 0)
  init(_ H: Int, _ W: Int) {
    self.H = H
    self.W = W

  }
  init(_ data: InlineArray<1, InlineArray<2, Double>>) {
    H = 1
    W = 2
    data_[0] = data[0][0]
    data_[1] = data[0][1]
  }
  init(_ data: InlineArray<2, InlineArray<2, Double>>) {
    H = 2
    W = 2
    data_[0] = data[0][0]
    data_[1] = data[0][1]
    data_[2] = data[1][0]
    data_[3] = data[1][1]
  }
  subscript(_ y: Int, _ x: Int) -> Double {
    get { data_[y * W + x] }
    set { data_[y * W + x] = newValue }
  }
  static func += (a: inout Self, b: Self) {
    for y in 0..<a.H { for x in 0..<a.W { a[y, x] += b[y, x] } }
  }
  static func -= (a: inout Self, b: Self) {
    for y in 0..<a.H { for x in 0..<a.W { a[y, x] -= b[y, x] } }
  }
  static func *= (a: inout Self, scalar: Double) {
    for y in 0..<a.H { for x in 0..<a.W { a[y, x] *= scalar } }
  }
  static func + (a: Self, b: Self) -> Self {
    var a = a
    a += b
    return a
  }
  static func - (a: Self, b: Self) -> Self {
    var a = a
    a -= b
    return a
  }
  static prefix func - (a: Self) -> Self {
    var ret = Self(a.H, a.W)
    for y in 0..<a.H { for x in 0..<a.W { ret[y, x] = -a[y, x] } }
    return ret
  }
  static func * (a: Self, scalar: Double) -> Self {
    var a = a
    a *= scalar
    return a
  }
  static func * (scalar: Double, a: Self) -> Self {
    var a = a
    a *= scalar
    return a
  }
  static func * (a: Self, b: Self) -> Self {
    var ret = Self(a.H, b.W)
    for y in 0..<a.H {
      for x in 0..<b.W {
        var sum = 0.0
        for k in 0..<a.W { sum += a[y, k] * b[k, x] }
        ret[y, x] = sum
      }
    }
    return ret
  }
  func transpose() -> Self {
    var ret = Self(W, H)
    for y in 0..<W { for x in 0..<H { ret[y, x] = self[x, y] } }
    return ret
  }
}
func det(_ a: Matrix) -> Double { a[0, 0] * a[1, 1] - a[0, 1] * a[1, 0] }
func inv(_ a: Matrix) -> Matrix {
  let d = det(a)
  return Matrix([[a[1, 1] / d, -a[0, 1] / d], [-a[1, 0] / d, a[0, 0] / d]])
}
func llt(_ a: Matrix) -> Matrix {
  Matrix([
    [sqrt(a[0, 0]), 0],
    [a[1, 0] / sqrt(a[0, 0]), sqrt(a[1, 1] - a[1, 0] * a[1, 0] / a[0, 0])],
  ])
}
// C++のnormal_distributionに相当する標準正規乱数をBox–Muller法で生成する。
func standardNormal(_ rng: inout mt19937_64) -> Double {
  let u = Double.random(in: Double.leastNonzeroMagnitude..<1, using: &rng)
  let v = Double.random(in: 0..<1, using: &rng)
  return sqrt(-2 * log(u)) * cos(2 * Double.pi * v)
}
func randNormal(_ N: Int, _ rng: inout mt19937_64) -> Matrix {
  var ret = Matrix(N, 1)
  for i in 0..<N { ret[i, 0] = standardNormal(&rng) }
  return ret
}

// lib/mcmc.hpp — MCMC法の状態を管理するクラス
/*************************************************************************
 * 05_kalman_mcmc.cpp から必要:
 * MCMC の状態管理・観測履歴蓄積・再サンプリング更新を行う。
 *************************************************************************/
// 各観測をセグメントごとに見たときの、split候補ごとの左右カウント。
struct SegmentObservationCounts {
  var left_counts = Array(repeating: 0, count: SEGMENT_LENGTH - 1)
  var right_counts = Array(repeating: 0, count: SEGMENT_LENGTH - 1)
}
// 経路情報を加工した後にも必要な、観測ごとの状態を保持する。
struct ObservationState {
  var observed_cost: Double
  var noise_variance: Double
  var current_predicted_cost: Double
}
// セグメントの split 位置と左右コスト。
struct SegmentParameters {
  var split_index: Int
  var left_cost: Double
  var right_cost: Double
}
func segmentCostAtBin(_ parameters: SegmentParameters, _ bin_index: Int) -> Double {
  bin_index <= parameters.split_index ? parameters.left_cost : parameters.right_cost
}
// 各セグメントの事後分布を管理する。
struct SegmentPosteriorState {
  var parameters = SegmentParameters(
    split_index: INITIAL_SPLIT_INDEX, left_cost: INITIAL_EDGE_COST, right_cost: INITIAL_EDGE_COST)
  var observation_counts: [SegmentObservationCounts] = []
  var relevant_observation_indices: [Int] = []
  var mean_cost_by_bin = Array(repeating: INITIAL_EDGE_COST, count: SEGMENT_LENGTH)
  var var_cost_by_bin = Array(repeating: 0.0, count: SEGMENT_LENGTH)
}
// 観測誤差の分散を計算する。
func computeObservationNoiseVariance(_ observed_cost: Double) -> Double {
  observed_cost * observed_cost * MULTIPLICATIVE_NOISE_VARIANCE + ROUNDING_NOISE_VARIANCE
}
// clampされた正規分布からサンプルを生成する。
func sampleTruncatedNormal(_ mean: Double, _ sigma: Double, _ rng: inout mt19937_64) -> Double {
  min(MAX_EDGE_COST, max(MIN_EDGE_COST, mean + sigma * standardNormal(&rng)))
}
// セグメントの事後分布を構築するための split 候補ごとの項。
struct SegmentPosteriorTerms {
  var log_weights = Array(repeating: 0.0, count: SEGMENT_LENGTH - 1)
  var precision = Array(repeating: Matrix(2, 2), count: SEGMENT_LENGTH - 1)
  var weighted_mean = Array(repeating: Matrix(1, 2), count: SEGMENT_LENGTH - 1)
}
// セグメントのパラメータをサンプルする。
func sampleSegmentParameters(_ posterior: SegmentPosteriorTerms, _ rng: inout mt19937_64)
  -> SegmentParameters
{
  var weights = Array(repeating: 0.0, count: SEGMENT_LENGTH - 1)
  for split_candidate in 0..<(SEGMENT_LENGTH - 1) {
    weights[split_candidate] = exp(posterior.log_weights[split_candidate])
  }
  // C++のdiscrete_distributionに相当する重み付き抽選。
  let threshold = Double.random(in: 0..<weights.reduce(0, +), using: &rng)
  var cumulative = 0.0
  var split_index = weights.count - 1
  for i in weights.indices {
    cumulative += weights[i]
    if threshold < cumulative {
      split_index = i
      break
    }
  }
  let covariance = inv(posterior.precision[split_index])
  let mean = covariance * posterior.weighted_mean[split_index].transpose()
  let basis = llt(covariance)
  let sampled_costs = mean + basis * randNormal(2, &rng)
  return SegmentParameters(
    split_index: split_index,
    left_cost: min(MAX_EDGE_COST, max(MIN_EDGE_COST, sampled_costs[0, 0])),
    right_cost: min(MAX_EDGE_COST, max(MIN_EDGE_COST, sampled_costs[1, 0])))
}
// MCMCの状態を管理する。
struct McmcState {
  var segments = Array(repeating: SegmentPosteriorState(), count: SEGMENT_COUNT)
  // observation_index は observations と各 segment.observation_counts で共通。
  var observations: [ObservationState] = []

  // 観測を追加する。
  mutating func observe(_ path_edges: [PathEdge], _ observed_cost: Double) {
    let noise_variance = computeObservationNoiseVariance(observed_cost)
    addObservation(path_edges, observed_cost, noise_variance)
  }
  // セグメントを再サンプリングする。
  mutating func resample(_ rng: inout mt19937_64) {
    // 1. 各セグメント・各位置・各試行のサンプルを保存する。
    var sample_costs = Array(
      repeating: Array(
        repeating: Array(repeating: 0.0, count: RESAMPLE_COUNT), count: SEGMENT_LENGTH),
      count: SEGMENT_COUNT)
    // 2. 各セグメントを RESAMPLE_COUNT 回ずつサンプルし直す。
    for trial in 0..<RESAMPLE_COUNT {
      for segment_index in 0..<SEGMENT_COUNT {
        resampleSegment(segment_index, &rng)
        // 3. 各位置の辺コストサンプルに直して保存する。
        for bin_index in 0..<SEGMENT_LENGTH {
          let sampled_cost = segmentCostAtBin(segments[segment_index].parameters, bin_index)
          sample_costs[segment_index][bin_index][trial] = sampled_cost
        }
      }
    }
    // 4. 保存したサンプル列から平均と分散を計算する。
    for segment_index in 0..<SEGMENT_COUNT {
      for bin_index in 0..<SEGMENT_LENGTH {
        var sum = 0.0
        for trial in 0..<RESAMPLE_COUNT { sum += sample_costs[segment_index][bin_index][trial] }
        let mean = sum / Double(RESAMPLE_COUNT)
        segments[segment_index].mean_cost_by_bin[bin_index] = mean
        var variance_sum = 0.0
        for trial in 0..<RESAMPLE_COUNT {
          let diff = sample_costs[segment_index][bin_index][trial] - mean
          variance_sum += diff * diff
        }
        segments[segment_index].var_cost_by_bin[bin_index] = variance_sum / Double(RESAMPLE_COUNT)
      }
    }
  }
  // 辺の平均コストを取得する。
  func edgeMean(_ edge_index: Int) -> Double {
    let path_edge = getPathEdge(edge_index)
    return segments[path_edge.segment_index].mean_cost_by_bin[path_edge.bin_index]
  }
  // 辺の分散を取得する。
  func edgeVariance(_ edge_index: Int) -> Double {
    let path_edge = getPathEdge(edge_index)
    return segments[path_edge.segment_index].var_cost_by_bin[path_edge.bin_index]
  }
  // 観測を追加し、経路情報はセグメントごとのカウントへ加工してから捨てる。
  mutating func addObservation(
    _ path_edges: [PathEdge], _ observed_cost: Double, _ noise_variance: Double
  ) {
    for segment_index in 0..<SEGMENT_COUNT {
      segments[segment_index].observation_counts.append(SegmentObservationCounts())
    }
    var visited_segment = Array(repeating: false, count: SEGMENT_COUNT)
    var predicted_cost = 0.0
    for edge in path_edges {
      if !visited_segment[edge.segment_index] {
        segments[edge.segment_index].relevant_observation_indices.append(observations.count)
      }
      visited_segment[edge.segment_index] = true
      for split_candidate in 0..<(SEGMENT_LENGTH - 1) {
        if edge.bin_index <= split_candidate {
          segments[edge.segment_index].observation_counts[observations.count].left_counts[
            split_candidate] += 1
        } else {
          segments[edge.segment_index].observation_counts[observations.count].right_counts[
            split_candidate] += 1
        }
      }
      predicted_cost += segmentCostAtBin(segments[edge.segment_index].parameters, edge.bin_index)
    }
    observations.append(
      ObservationState(
        observed_cost: observed_cost, noise_variance: noise_variance,
        current_predicted_cost: predicted_cost))
  }
  // セグメントの事後分布を構築する。
  func buildSegmentPosterior(_ segment_index: Int) -> SegmentPosteriorTerms {
    var posterior = SegmentPosteriorTerms()
    let prior_precision = 1.0 / (INITIAL_EDGE_SIGMA * INITIAL_EDGE_SIGMA)
    let prior_weighted_mean = INITIAL_EDGE_COST * prior_precision
    for split_candidate in 0..<(SEGMENT_LENGTH - 1) {
      posterior.precision[split_candidate] = Matrix([
        [prior_precision, 0.0], [0.0, prior_precision],
      ])
      posterior.weighted_mean[split_candidate] = Matrix([[prior_weighted_mean, prior_weighted_mean]])
    }
    let segment = segments[segment_index]
    for observation_index in segment.relevant_observation_indices {
      let observation = observations[observation_index]
      let counts = segment.observation_counts[observation_index]
      // 現在の全体予測からこのセグメントの旧寄与を戻し、
      // split 候補ごとの左/右コストだけで説明する観測値に直す。
      let normalized_observation =
        observation.observed_cost - observation.current_predicted_cost + segment.parameters
        .left_cost * Double(counts.left_counts[segment.parameters.split_index]) + segment.parameters
        .right_cost * Double(counts.right_counts[segment.parameters.split_index])
      let inv_noise_variance = 1.0 / observation.noise_variance
      for split_candidate in 0..<(SEGMENT_LENGTH - 1) {
        let left_right_counts = Matrix([
          [Double(counts.left_counts[split_candidate]),
           Double(counts.right_counts[split_candidate])]
        ])
        posterior.precision[split_candidate] +=
          left_right_counts.transpose() * inv_noise_variance * left_right_counts
        posterior.weighted_mean[split_candidate] +=
          normalized_observation * inv_noise_variance * left_right_counts
      }
    }
    var max_log_weight = -1e30
    for split_candidate in 0..<(SEGMENT_LENGTH - 1) {
      let precision_det = max(det(posterior.precision[split_candidate]), 1e-12)
      let quadratic_form =
        (posterior.weighted_mean[split_candidate] * inv(posterior.precision[split_candidate])
        * posterior.weighted_mean[split_candidate].transpose())[0, 0]
      posterior.log_weights[split_candidate] = -0.5 * log(precision_det) + 0.5 * quadratic_form
      max_log_weight = max(max_log_weight, posterior.log_weights[split_candidate])
    }
    for split_candidate in 0..<(SEGMENT_LENGTH - 1) {
      posterior.log_weights[split_candidate] -= max_log_weight
    }
    return posterior
  }
  // サンプルしたセグメントパラメータを適用する。
  mutating func applySegmentParameters(
    _ segment_index: Int, _ sampled_parameters: SegmentParameters
  ) {
    let segment = segments[segment_index]
    for observation_index in segment.relevant_observation_indices {
      let counts = segment.observation_counts[observation_index]
      observations[observation_index].current_predicted_cost +=
        (sampled_parameters.left_cost * Double(counts.left_counts[sampled_parameters.split_index])
          - segment.parameters.left_cost
          * Double(counts.left_counts[segment.parameters.split_index]))
        + (sampled_parameters.right_cost
          * Double(counts.right_counts[sampled_parameters.split_index]) - segment.parameters
          .right_cost * Double(counts.right_counts[segment.parameters.split_index]))
    }
    segments[segment_index].parameters = sampled_parameters
  }
  // セグメントを再サンプリングする。
  mutating func resampleSegment(_ segment_index: Int, _ rng: inout mt19937_64) {
    if segments[segment_index].relevant_observation_indices.isEmpty {
      let sampled_parameters = SegmentParameters(
        split_index: Int.random(in: 0...(SEGMENT_LENGTH - 2), using: &rng),
        left_cost: sampleTruncatedNormal(INITIAL_EDGE_COST, INITIAL_EDGE_SIGMA, &rng),
        right_cost: sampleTruncatedNormal(INITIAL_EDGE_COST, INITIAL_EDGE_SIGMA, &rng))
      applySegmentParameters(segment_index, sampled_parameters)
      return
    }
    let posterior = buildSegmentPosterior(segment_index)
    let sampled_parameters = sampleSegmentParameters(posterior, &rng)
    applySegmentParameters(segment_index, sampled_parameters)
  }
}

// 進捗に応じて、序盤は急減し終盤は緩やかに減少する補間値を返す
func exponentialDecrease(_ start: Double, _ end: Double, _ progress: Double) -> Double {
  return pow(start, 1.0 - progress) * pow(end, progress)
}

func calculateMixedVariance(
  _ kalman_mean: Double, _ kalman_variance: Double,
  _ mcmc_mean: Double, _ mcmc_variance: Double,
  _ edge_kalman_weight: Double,
  _ query_mcmc_weight: Double, _ mixed_mean: Double
) -> Double {
  // モデル独立を仮定した近似的なモーメント補間。
  let mixed_second_moment =
    edge_kalman_weight * (kalman_variance + kalman_mean * kalman_mean) + query_mcmc_weight
    * (mcmc_variance + mcmc_mean * mcmc_mean)
  let mixed_variance = mixed_second_moment - mixed_mean * mixed_mean
  return max(0.0, mixed_variance)
}

func main() {
  var graph = Graph(GRID_SIZE)

  var kalman_state1 = KalmanState(getPriorMean(), getPriorSegmentCovarianceModel1())
  var kalman_state2 = KalmanState(getPriorMean(), getPriorSegmentCovarianceModel2())

  var rng = mt19937_64(seed: 0)
  var mcmc_state = McmcState()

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
      var mixed_mean = kalman_mean
      var mixed_variance = kalman_variance
      // MCMC法はサンプルが集まるまで精度に不安があるため、序盤は利用しない。
      // MCMC法モデルはM=2のみを仮定しているため、M=1の場合は混合を行わない。
      if i > 100 && is_model2 {
        let mcmc_mean = mcmc_state.edgeMean(edge_index)
        let mcmc_variance = mcmc_state.edgeVariance(edge_index)

        let query_mcmc_weight = 0.5
        let edge_kalman_weight = 1.0 - query_mcmc_weight

        mixed_mean =
          edge_kalman_weight * kalman_mean + query_mcmc_weight * mcmc_mean
        mixed_variance = calculateMixedVariance(
          kalman_mean, kalman_variance, mcmc_mean, mcmc_variance,
          edge_kalman_weight, query_mcmc_weight, mixed_mean)
      }
      mixed_cost[edge_index] =
        max(0.0, mixed_mean - lcb_value * sqrt(mixed_variance))
    }
    graph.setCost(mixed_cost)

    let (vpath, epath) = graph.findShortestPath(vs, vg)
    let path_edges = buildPathEdges(epath)
    output(vpath)

    let observed_distance = Double.stdin

    kalman_state1.observe(path_edges, observed_distance)
    kalman_state2.observe(path_edges, observed_distance)

    mcmc_state.observe(path_edges, observed_distance)

    if is_model2 {
      mcmc_state.resample(&rng)
    }
  }
  return
}

main()
