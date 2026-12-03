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
// This file contains a modified version of the beam search library by eijirou.
// https://eijirou-kyopro.hatenablog.com/entry/2024/02/01/115639

// このファイルは ahc_book_samples の 03_koutiku/src/08_euler_action.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation
import AtCoder
import MT19937

/**************************************************************/
// Euler Tour の辺を保持する差分更新ビームサーチライブラリ
// Hashを用いた同一盤面除去をする場合は
// Hash, Action, Score, State を自分で定義、実装して
// using BeamSearchUser = BeamSearch<Hash, Action, Score, StateBase>;
// Hashの処理を記述するのが面倒な場合は
// Action, Score, State を自分で定義、実装して
// using BeamSearchUser = BeamSearchNoHash<Action, Score, StateBase>;
// と記述し、
// BeamSearchUser beamSearch;
// を用いてビームサーチを実行する。
// Action以外はそれぞれのconceptに準拠している必要がある。
/**************************************************************/

protocol ScoreConcept: Comparable, ExpressibleByIntegerLiteral {
  static var min: Self { get }
  static var max: Self { get }
}

// 連想配列
// Keyにハッシュ関数を適用しない
// open addressing with linear probing
// unordered_mapよりも速い
// nは格納する要素数よりも16倍ほど大きくする
struct HashMap<Key: BinaryInteger, T: AdditiveArithmetic> {
  init(_ n: UInt32) {
    var n = n
    if n % 2 == 0 { n += 1 }
    n_ = n
    valid_ = [Bool](repeating: false, count: Int(n_))
    data_ = [(Key, T)](repeating: (.zero, .zero), count: Int(n_))
  }
  // 戻り値
  // - 存在するならtrue、存在しないならfalse
  // - index
  func getIndex(_ key: Key) -> (Bool, Int) {
    var i: Key = key % Key(n_)
    while valid_[Int(i)] {
      if data_[Int(i)].0 == key { return (true, Int(i)) }
      i += 1
      if i == Key(n_) { i = 0 }
    }
    return (false, Int(i))
  }
  // 指定したindexにkeyとvalueを格納する
  mutating func set(_ i: Int, _ key: Key, _ value: T) {
    valid_[i] = true
    data_[i] = (key, value)
  }
  // 指定したindexのvalueを返す
  func get(_ i: Int) -> T {
    assert(valid_[i])
    return data_[i].1
  }
  mutating func clear() {
    for i in valid_.indices { valid_[i] = false }
  }
  private var n_: UInt32
  private var valid_: [Bool]
  private var data_: [(Key, T)]
}

typealias HashConcept = UnsignedInteger

protocol StateConcept {
  associatedtype HashType: HashConcept
  associatedtype ScoreType: ScoreConcept
  associatedtype ActionType
  typealias SelectorType = EdgeBeamSearchInternal<HashType, ActionType, ScoreType>.Selector

  mutating func expand(_ parent: Int, _ selector: inout SelectorType)
  mutating func advanceForward(_ action: ActionType)
  mutating func advanceBackward(_ action: ActionType)
}

struct EdgeBeamSearch<Hash: HashConcept, Action: Equatable, Score: ScoreConcept, State: StateConcept>
where State.HashType == Hash,
  State.ScoreType == Score,
  State.ActionType == Action
{}

enum EdgeBeamSearchInternal<Hash: HashConcept, Action, Score: ScoreConcept> {
  // ビームサーチの設定
  struct Config {
    var max_turn: Int
    var beam_width: Int
    var max_action_size: Int
    // 実行可能解が見つかったらすぐに返すかどうか
    // ビーム内のターンと問題文のターンが同じレイヤーで、
    // かつターン数最小化問題であればtrueにする。
    // そうでなければfalse
    var return_finished_immediately: Bool
  }
  struct Param {
    var max_turn: Int
    var beam_width: Int
    var tour_capacity: Int
    var hash_map_capacity: UInt32
    var return_finished_immediately: Bool
    init(_ config: Config) {
      max_turn = config.max_turn
      beam_width = config.beam_width
      tour_capacity = (config.max_action_size + 2) * config.beam_width * 4
      hash_map_capacity = UInt32((config.max_action_size + 2) * config.beam_width * 16)
      return_finished_immediately = config.return_finished_immediately
    }
  }
  // 展開するノードの候補を表す構造体
  struct Candidate {
    var action: Action
    var score: Score
    var hash: Hash
    var parent: Int
    init(_ action: Action, _ score: Score, _ hash: Hash, _ parent: Int) {
      self.action = action
      self.score = score
      self.hash = hash
      self.parent = parent
    }
  }
  // ノードの候補から実際に追加するものを選ぶクラス
  // ビーム幅の個数だけ、評価がよいものを選ぶ
  // ハッシュ値が一致したものについては、評価がよいほうのみを残す
  struct Selector: ~Copyable {
    init(_ param: Param) {
      hash_to_index_ = HashMap(param.hash_map_capacity)
      beam_width = param.beam_width
      candidates_.reserveCapacity(beam_width)
      full_ = false
      scores_ = [(Score, Int)](repeating: (0, 0), count: beam_width)
      for i in 0..<beam_width { scores_[i] = (0, i) }
    }
    // 候補を追加する
    // ターン数最小化型の問題で、candidateによって実行可能解が得られる場合にのみ finished = true とする
    // ビーム幅分の候補をCandidateを追加したときにsegment treeを構築する
    mutating func push(_ action: Action, _ score: Score, _ hash: Hash, _ parent: Int, _ finished: Bool) {
      let candidate = Candidate(action, score, hash, parent)
      if finished {
        finished_candidates_.append(candidate)
        return
      }
      if full_ && score <= st_.all_prod().0 {
        // 保持しているどの候補よりも評価値が小さくないとき
        return
      }
      let (valid, i) = hash_to_index_.getIndex(candidate.hash)
      if valid {
        let j = hash_to_index_.get(i)
        if candidate.hash == candidates_[j].hash {
          // ハッシュ値が等しいものが存在しているとき
          if full_ {
            // segment treeが構築されている場合
            if score > st_.get(j).0 {
              candidates_[j] = candidate
              st_.set(j, (score, j))
            }
          } else {
            // segment treeが構築されていない場合
            if score > scores_[j].0 {
              candidates_[j] = candidate
              scores_[j].0 = score
            }
          }
          return
        }
      }
      if full_ {
        // segment treeが構築されている場合
        let j = st_.all_prod().1
        hash_to_index_.set(i, candidate.hash, j)
        candidates_[j] = candidate
        st_.set(j, (score, j))
      } else {
        // segment treeが構築されていない場合
        let j = candidates_.count
        hash_to_index_.set(i, candidate.hash, j)
        candidates_.append(candidate)
        scores_[j].0 = score
        if candidates_.count == beam_width {
          // 保持している候補がビーム幅分になったときにsegment treeを構築する
          full_ = true
          st_ = MaxSegtree(scores_)
        }
      }
    }
    // 選んだ候補を返す
    func select() -> [Candidate] { candidates_ }
    // 実行可能解が見つかったか
    func haveFinished() -> Bool { !finished_candidates_.isEmpty }
    // 実行可能解に到達するCandidateを返す
    func getFinishedCandidates() -> [Candidate] { finished_candidates_ }
    // 最もよいCandidateを返す
    mutating func calculateBestCandidate() -> Candidate {
      if full_ {
        var best = 0
        for i in 0..<beam_width {
          if st_.get(i).0 > st_.get(best).0 { best = i }
        }
        return candidates_[best]
      } else {
        var best = 0
        for i in 0..<candidates_.count {
          if scores_[i].0 > scores_[best].0 { best = i }
        }
        return candidates_[best]
      }
    }
    mutating func clear() {
      candidates_.removeAll(keepingCapacity: true)
      hash_to_index_.clear()
      full_ = false
    }
    mutating func clearFinishedCandidates() { finished_candidates_.removeAll(keepingCapacity: true) }

    // 削除可能な優先度付きキュー（大きいほど良いScore用）
    private enum MaxOperation: SegTreeOperator {
      typealias S = (Score, Int)

      static func op(_ a: S, _ b: S) -> S {
        if a.0 <= b.0 { return a } else { return b }
      }

      static var e: S { (Score.max, -1) }
    }
    private typealias MaxSegtree = SegTree<MaxOperation>
    private var beam_width: Int
    private var candidates_: [Candidate] = []
    private var hash_to_index_: HashMap<Hash, Int>
    private var full_ = false
    private var scores_: [(Score, Int)]
    private var st_ = MaxSegtree()
    private var finished_candidates_: [Candidate] = []
  }
  // Euler Tourを管理するためのクラス
  struct Tree<State: StateConcept>
  where State.HashType == Hash, State.ScoreType == Score, State.ActionType == Action, Action: Equatable {
    init(_ state: State, _ param: Param) {
      state_ = state
      curr_tour_.reserveCapacity(param.tour_capacity)
      next_tour_.reserveCapacity(param.tour_capacity)
      leaves_.reserveCapacity(param.beam_width)
      buckets_ = [[(Action, Score, Hash)]](repeating: [], count: param.beam_width)
    }
    // 状態を更新しながら深さ優先探索を行い、次のノードの候補を全てselectorに追加する
    mutating func dfs(_ selector: inout Selector) {
      if curr_tour_.isEmpty {
        // 最初のターン
        state_.expand(0, &selector)
        return
      }
      for (leaf_index, action) in curr_tour_ {
        if leaf_index >= 0 {
          // 葉
          state_.advanceForward(action)
          let (score, hash) = leaves_[leaf_index]
          _ = (score, hash)
          state_.expand(leaf_index, &selector)
          state_.advanceBackward(action)
        } else if leaf_index == -1 {
          // 前進辺
          state_.advanceForward(action)
        } else {
          // 後退辺
          state_.advanceBackward(action)
        }
      }
    }
    // 木を更新する
    mutating func update(_ candidates: [Candidate]) {
      leaves_.removeAll(keepingCapacity: true)
      if curr_tour_.isEmpty {
        // 最初のターン
        for candidate in candidates {
          curr_tour_.append((leaves_.count, candidate.action))
          leaves_.append((candidate.score, candidate.hash))
        }
        return
      }
      for candidate in candidates {
        buckets_[candidate.parent].append((candidate.action, candidate.score, candidate.hash))
      }
      var it = 0
      // 一本道を反復しないようにする
      while curr_tour_[it].0 == -1 && curr_tour_[it].1 == curr_tour_.last!.1 {
        let action = curr_tour_[it].1
        it += 1
        state_.advanceForward(action)
        direct_road_.append(action)
        curr_tour_.removeLast()
      }
      // 葉の追加や不要な辺の削除をする
      while it != curr_tour_.count {
        let (leaf_index, action) = curr_tour_[it]
        it += 1
        if leaf_index >= 0 {
          // 葉
          if buckets_[leaf_index].isEmpty { continue }
          next_tour_.append((-1, action))
          for (new_action, score, hash) in buckets_[leaf_index] {
            let new_leaf_index = leaves_.count
            next_tour_.append((new_leaf_index, new_action))
            leaves_.append((score, hash))
          }
          buckets_[leaf_index].removeAll(keepingCapacity: true)
          next_tour_.append((-2, action))
        } else if leaf_index == -1 {
          // 前進辺
          next_tour_.append((-1, action))
        } else {
          // 後退辺
          let (old_leaf_index, old_action) = next_tour_.last!
          _ = old_action
          if old_leaf_index == -1 {
            next_tour_.removeLast()
          } else {
            next_tour_.append((-2, action))
          }
        }
      }
      swap(&curr_tour_, &next_tour_)
      next_tour_.removeAll(keepingCapacity: true)
    }
    // 根からのパスを取得する
    func calculatePath(_ parent: Int, _ turn: Int) -> [Action] {
      // cerr << curr_tour_.size() << endl;
      var ret = direct_road_
      ret.reserveCapacity(turn)
      for (leaf_index, action) in curr_tour_ {
        if leaf_index >= 0 {
          if leaf_index == parent {
            ret.append(action)
            return ret
          }
        } else if leaf_index == -1 {
          ret.append(action)
        } else {
          ret.removeLast()
        }
      }
      assert(false)
      return []
    }

    private var state_: State
    private var curr_tour_: [(Int, Action)] = []
    private var next_tour_: [(Int, Action)] = []
    private var leaves_: [(Score, Hash)] = []
    private var buckets_: [[(Action, Score, Hash)]]
    private var direct_road_: [Action] = []
  }
}

extension EdgeBeamSearch {
  // ビームサーチを行う関数
  func beamSearch(_ config: EdgeBeamSearchInternal<Hash, Action, Score>.Config, _ state: State) -> [Action] {
    typealias Internal = EdgeBeamSearchInternal<Hash, Action, Score>
    let param = Internal.Param(config)
    var tree = Internal.Tree(state, param)
    // 新しいノード候補の集合
    var selector = Internal.Selector(param)
    // param.return_finished_immediately が false のときに、
    // 実行可能解の中で一番よいものを覚えておくための変数
    // ビームサーチ内で扱うturnと問題のturnが一致しないときに使う
    var best_score = Score.min
    var best_ret: [Action] = []
    for turn in 0..<config.max_turn {
      // Euler Tourでselectorに候補を追加する
      tree.dfs(&selector)
      if selector.haveFinished() {
        // ターン数最小化型の問題で実行可能解が見つかったとき
        if config.return_finished_immediately {
          let candidate = selector.getFinishedCandidates()[0]
          var ret = tree.calculatePath(candidate.parent, turn + 1)
          ret.append(candidate.action)
          return ret
        } else {
          for candidate in selector.getFinishedCandidates() {
            var ret = tree.calculatePath(candidate.parent, turn + 1)
            ret.append(candidate.action)
            if candidate.score > best_score {
              best_score = candidate.score
              best_ret = ret
            }
          }
        }
        selector.clearFinishedCandidates()
      }
      if selector.select().isEmpty { return best_ret }
      assert(!selector.select().isEmpty)
      if turn == config.max_turn - 1 {
        assert(selector.select().isEmpty)
        // ターン数固定型の問題で全ターンが終了したとき
        let best_candidate = selector.calculateBestCandidate()
        var ret = tree.calculatePath(best_candidate.parent, turn + 1)
        ret.append(best_candidate.action)
        return ret
      }
      // 木を更新する
      tree.update(selector.select())
      selector.clear()
    }
    assert(false)
    return []
  }
}

protocol StateConceptNoHash {
  associatedtype ScoreType: ScoreConcept
  associatedtype ActionType
  typealias SelectorType = EdgeBeamSearchNoHashInternal<ActionType, ScoreType>.Selector

  mutating func expand(_ parent: Int, _ selector: inout SelectorType)
  mutating func advanceForward(_ action: ActionType)
  mutating func advanceBackward(_ action: ActionType)
}

struct EdgeBeamSearchNoHash<Action: Equatable, Score: ScoreConcept, State: StateConceptNoHash>
where State.ScoreType == Score,
  State.ActionType == Action
{}

enum EdgeBeamSearchNoHashInternal<Action, Score: ScoreConcept> {
  // ビームサーチの設定
  struct Config {
    var max_turn: Int
    var beam_width: Int
    var max_action_size: Int
    // 実行可能解が見つかったらすぐに返すかどうか
    // ビーム内のターンと問題文のターンが同じレイヤーで、
    // かつターン数最小化問題であればtrueにする。
    // そうでなければfalse
    var return_finished_immediately: Bool
  }

  struct Param {
    var max_turn: Int
    var beam_width: Int
    var tour_capacity: Int
    var return_finished_immediately: Bool
    init(_ config: Config) {
      max_turn = config.max_turn
      beam_width = config.beam_width
      tour_capacity = (config.max_action_size + 2) * config.beam_width * 4
      return_finished_immediately = config.return_finished_immediately
    }
  }

  // 展開するノードの候補を表す構造体
  struct Candidate {
    var action: Action
    var score: Score
    var parent: Int
    init(_ action: Action, _ score: Score, _ parent: Int) {
      self.action = action
      self.score = score
      self.parent = parent
    }
  }

  // ノードの候補から実際に追加するものを選ぶクラス
  // ビーム幅の個数だけ、評価がよいものを選ぶ
  // ハッシュ値が一致したものについては、評価がよいほうのみを残す
  struct Selector: ~Copyable {

    init(_ param: Param) {
      beam_width = param.beam_width
      candidates_.reserveCapacity(beam_width)
      full_ = false
      scores_ = [(Score, Int)](repeating: (0, 0), count: beam_width)
      for i in 0..<beam_width { scores_[i] = (0, i) }
    }
    // 候補を追加する
    // ターン数最小化型の問題で、candidateによって実行可能解が得られる場合にのみ finished = true とする
    // ビーム幅分の候補をCandidateを追加したときにsegment treeを構築する
    mutating func push(_ action: Action, _ score: Score, _ parent: Int, _ finished: Bool) {
      let candidate = Candidate(action, score, parent)
      if finished {
        finished_candidates_.append(candidate)
        return
      }
      if full_ && score <= st_.all_prod().0 {
        // 保持しているどの候補よりもScoreが大きくないとき
        return
      }
      if full_ {
        // segment treeが構築されている場合
        let j = st_.all_prod().1
        candidates_[j] = candidate
        st_.set(j, (score, j))
      } else {
        // segment treeが構築されていない場合
        let j = candidates_.count
        candidates_.append(candidate)
        scores_[j].0 = score
        if candidates_.count == beam_width {
          // 保持している候補がビーム幅分になったときにsegment treeを構築する
          full_ = true
          st_ = MaxSegtree(scores_)
        }
      }
    }
    // 選んだ候補を返す
    func select() -> [Candidate] { candidates_ }
    // 実行可能解が見つかったか
    func haveFinished() -> Bool { !finished_candidates_.isEmpty }
    // 実行可能解に到達するCandidateを返す
    func getFinishedCandidates() -> [Candidate] { finished_candidates_ }
    // 最もよいCandidateを返す
    mutating func calculateBestCandidate() -> Candidate {
      if full_ {
        var best = 0
        for i in 0..<beam_width {
          if st_.get(i).0 > st_.get(best).0 { best = i }
        }
        return candidates_[best]
      } else {
        var best = 0
        for i in 0..<candidates_.count {
          if scores_[i].0 > scores_[best].0 { best = i }
        }
        return candidates_[best]
      }
    }
    mutating func clear() {
      candidates_.removeAll(keepingCapacity: true)
      full_ = false
    }
    mutating func clearFinishedCandidates() { finished_candidates_.removeAll(keepingCapacity: true) }

    // 削除可能な優先度付きキュー（大きいほど良いScore用）
    private enum MaxOperation: SegTreeOperator {
      typealias S = (Score, Int)

      static func op(_ a: S, _ b: S) -> S {
        if a.0 <= b.0 { return a } else { return b }
      }

      static var e: S { (Score.max, -1) }
    }
    private typealias MaxSegtree = SegTree<MaxOperation>
    private var beam_width: Int
    private var candidates_: [Candidate] = []
    private var full_ = false
    private var scores_: [(Score, Int)]
    private var st_ = MaxSegtree()
    private var finished_candidates_: [Candidate] = []
  }

  // Euler Tourを管理するためのクラス
  struct Tree<State: StateConceptNoHash>
  where State.ScoreType == Score, State.ActionType == Action, Action: Equatable {
    init(_ state: State, _ param: Param) {
      state_ = state
      curr_tour_.reserveCapacity(param.tour_capacity)
      next_tour_.reserveCapacity(param.tour_capacity)
      leaves_.reserveCapacity(param.beam_width)
      buckets_ = [[(Action, Score)]](repeating: [], count: param.beam_width)
    }
    // 状態を更新しながら深さ優先探索を行い、次のノードの候補を全てselectorに追加する
    mutating func dfs(_ selector: inout Selector) {
      if curr_tour_.isEmpty {
        // 最初のターン
        state_.expand(0, &selector)
        return
      }
      for (leaf_index, action) in curr_tour_ {
        if leaf_index >= 0 {
          // 葉
          state_.advanceForward(action)
          let score = leaves_[leaf_index]
          _ = score
          state_.expand(leaf_index, &selector)
          state_.advanceBackward(action)
        } else if leaf_index == -1 {
          // 前進辺
          state_.advanceForward(action)
        } else {
          // 後退辺
          state_.advanceBackward(action)
        }
      }
    }
    // 木を更新する
    mutating func update(_ candidates: [Candidate]) {
      leaves_.removeAll(keepingCapacity: true)
      if curr_tour_.isEmpty {
        // 最初のターン
        for candidate in candidates {
          curr_tour_.append((leaves_.count, candidate.action))
          leaves_.append(candidate.score)
        }
        return
      }
      for candidate in candidates {
        buckets_[candidate.parent].append((candidate.action, candidate.score))
      }
      var it = 0
      // 一本道を反復しないようにする
      while curr_tour_[it].0 == -1 && curr_tour_[it].1 == curr_tour_.last!.1 {
        let action = curr_tour_[it].1
        it += 1
        state_.advanceForward(action)
        direct_road_.append(action)
        curr_tour_.removeLast()
      }
      // 葉の追加や不要な辺の削除をする
      while it != curr_tour_.count {
        let (leaf_index, action) = curr_tour_[it]
        it += 1
        if leaf_index >= 0 {
          // 葉
          if buckets_[leaf_index].isEmpty { continue }
          next_tour_.append((-1, action))
          for (new_action, score) in buckets_[leaf_index] {
            let new_leaf_index = leaves_.count
            next_tour_.append((new_leaf_index, new_action))
            leaves_.append(score)
          }
          buckets_[leaf_index].removeAll(keepingCapacity: true)
          next_tour_.append((-2, action))
        } else if leaf_index == -1 {
          // 前進辺
          next_tour_.append((-1, action))
        } else {
          // 後退辺
          let (old_leaf_index, old_action) = next_tour_.last!
          _ = old_action
          if old_leaf_index == -1 {
            next_tour_.removeLast()
          } else {
            next_tour_.append((-2, action))
          }
        }
      }
      swap(&curr_tour_, &next_tour_)
      next_tour_.removeAll(keepingCapacity: true)
    }
    // 根からのパスを取得する
    func calculatePath(_ parent: Int, _ turn: Int) -> [Action] {
      // cerr << curr_tour_.size() << endl;
      var ret = direct_road_
      ret.reserveCapacity(turn)
      for (leaf_index, action) in curr_tour_ {
        if leaf_index >= 0 {
          if leaf_index == parent {
            ret.append(action)
            return ret
          }
        } else if leaf_index == -1 {
          ret.append(action)
        } else {
          ret.removeLast()
        }
      }
      assert(false)
      return []
    }

    private var state_: State
    private var curr_tour_: [(Int, Action)] = []
    private var next_tour_: [(Int, Action)] = []
    private var leaves_: [Score] = []
    private var buckets_: [[(Action, Score)]]
    private var direct_road_: [Action] = []
  }
}

extension EdgeBeamSearchNoHash {
  // ビームサーチを行う関数
  func beamSearch(_ config: EdgeBeamSearchNoHashInternal<Action, Score>.Config, _ state: State) -> [Action] {
    typealias Internal = EdgeBeamSearchNoHashInternal<Action, Score>
    let param = Internal.Param(config)
    var tree = Internal.Tree(state, param)
    // 新しいノード候補の集合
    var selector = Internal.Selector(param)
    // param.return_finished_immediately が false のときに、
    // 実行可能解の中で一番よいものを覚えておくための変数
    // ビームサーチ内で扱うturnと問題のturnが一致しないときに使う
    var best_score = Score.min
    var best_ret: [Action] = []
    for turn in 0..<config.max_turn {
      // Euler Tourでselectorに候補を追加する
      tree.dfs(&selector)
      if selector.haveFinished() {
        // ターン数最小化型の問題で実行可能解が見つかったとき
        if config.return_finished_immediately {
          let candidate = selector.getFinishedCandidates()[0]
          var ret = tree.calculatePath(candidate.parent, turn + 1)
          ret.append(candidate.action)
          return ret
        } else {
          for candidate in selector.getFinishedCandidates() {
            var ret = tree.calculatePath(candidate.parent, turn + 1)
            ret.append(candidate.action)
            if candidate.score > best_score {
              best_score = candidate.score
              best_ret = ret
            }
          }
        }
        selector.clearFinishedCandidates()
      }
      if selector.select().isEmpty { return best_ret }
      assert(!selector.select().isEmpty)
      if turn == config.max_turn - 1 {
        // ターン数固定型の問題で全ターンが終了したとき
        let best_candidate = selector.calculateBestCandidate()
        var ret = tree.calculatePath(best_candidate.parent, turn + 1)
        ret.append(best_candidate.action)
        return ret
      }
      // 木を更新する
      tree.update(selector.select())
      selector.clear()
    }
    assert(false)
    return []
  }
}

/*
ここまでライブラリの実装
コピーアンドペーストして使う
*/

let N = 30
let ALL_BALL_SIZE = N * (N + 1) / 2

let MAX_TURN = 10000
let BEAM_WIDTH = 3000
let MAX_ACTION_SIZE = 2
let TARGET_COEFFICIENT = 600

// 座標(x,y)に対応するピラミッドのインデックスを返す
func getPyramidIndex(_ x: Int, _ y: Int) -> Int {
  return x * (x + 1) / 2 + y
}

typealias Hash = UInt64
// typealias Hash = UInt32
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
typealias Score = Int
extension Int: ScoreConcept {}
struct Action: Equatable {
  var x1: Int8
  var y1: Int8
  var x2: Int8
  var y2: Int8

  init(_ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int) {
    self.x1 = Int8(x1)
    self.y1 = Int8(y1)
    self.x2 = Int8(x2)
    self.y2 = Int8(y2)
  }
}

struct StateBase: StateConcept {
  typealias HashType = Hash
  typealias ScoreType = Score
  typealias ActionType = Action

  var b_: [[Int]] = []  // ボール番号
  var positions_ = [(Int, Int)](repeating: (0, 0), count: ALL_BALL_SIZE)  // ボール番号に対応する座標
  var target_ball_ = 0  // 今正しい位置に置きたいボール番号
  var p_ = 0  // 初期値から見たi*ボールiの高さの相対値の総和
  var hash_: Hash = 0  // ハッシュ値
  var target_ball_history_: [Int] = []  // これまでにターゲットにしたボールの履歴(advanceBackward用)
  var hash_history_: [Hash] = []  // これまでのハッシュ値の履歴(advanceBackward用)

  init() {
    b_ = b
    hash_history_.reserveCapacity(MAX_TURN)
    target_ball_history_.reserveCapacity(MAX_TURN)

    for x in 0..<N {
      for y in stride(from: 0, through: x, by: 1) {
        positions_[b_[x][y]] = (x, y)
      }
    }

    let new_target_ball = getTarget(0)
    self.p_ = 0
    self.target_ball_ = new_target_ball
    self.hash_ = 0
  }

  mutating func pushCandidate(
    _ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int, _ parent: Int, _ selector: inout SelectorType
  ) {
    assert(x1 > x2)
    assert(b_[x1][y1] < b_[x2][y2])

    let new_action = Action(x1, y1, x2, y2)

    advanceForward(new_action)
    let new_target_ball = self.target_ball_
    let new_p = self.p_
    let new_hash = self.hash_
    let new_score = TARGET_COEFFICIENT * new_target_ball + new_p
    let finished = (new_target_ball == ALL_BALL_SIZE)
    advanceBackward(new_action)

    selector.push(new_action, new_score, new_hash, parent, finished)
  }

  // 次の状態候補を全てselectorに追加する
  mutating func expand(_ parent: Int, _ selector: inout SelectorType) {

    let (x, y) = positions_[target_ball_]

    if canMoveLeft(x, y) {
      pushCandidate(x, y, x - 1, y - 1, parent, &selector)
    }
    if canMoveRight(x, y) {
      pushCandidate(x, y, x - 1, y, parent, &selector)
    }
  }

  // actionを実行して次の状態に遷移する
  mutating func advanceForward(_ action: Action) {
    hash_history_.append(hash_)
    target_ball_history_.append(target_ball_)

    p_ += b_[Int(action.x2)][Int(action.y2)] - b_[Int(action.x1)][Int(action.y1)]
    hash_ ^= index_hash[getPyramidIndex(Int(action.x1), Int(action.y1))]

    swapBalls(Int(action.x1), Int(action.y1), Int(action.x2), Int(action.y2))
    let new_target_ball = getTarget(target_ball_)
    // 今運んでいるボールが揃ってない時
    if target_ball_ == new_target_ball {
      hash_ ^= index_hash[getPyramidIndex(Int(action.x2), Int(action.y2))]
    }
    // 今運んでいるボールが揃った時
    else {
      hash_ ^= sorted_hash[getPyramidIndex(Int(action.x2), Int(action.y2))]

      if new_target_ball < ALL_BALL_SIZE {
        let (new_x, new_y) = positions_[new_target_ball]
        hash_ ^= index_hash[getPyramidIndex(new_x, new_y)]
      }
    }
    target_ball_ = new_target_ball
  }

  // actionを実行する前の状態に遷移する
  // 今の状態は、親からactionを実行して遷移した状態である
  mutating func advanceBackward(_ action: Action) {
    swapBalls(Int(action.x1), Int(action.y1), Int(action.x2), Int(action.y2))
    p_ -= b_[Int(action.x2)][Int(action.y2)] - b_[Int(action.x1)][Int(action.y1)]
    if !hash_history_.isEmpty {
      hash_ = hash_history_.last!
      hash_history_.removeLast()
    }
    if !target_ball_history_.isEmpty {
      target_ball_ = target_ball_history_.last!
      target_ball_history_.removeLast()
    }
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
typealias BeamSearchUser = EdgeBeamSearch<Hash, Action, Score, StateBase>
typealias State = StateBase

let beam_search = BeamSearchUser()

// 解を出力する
func output(_ answer: [Action]) {
  print(answer.count)
  for action in answer {
    print(Int(action.x1), Int(action.y1), Int(action.x2), Int(action.y2))
  }
}

func main() {
  input()
  preprocess()
  var answer: [Action] = []
  let config = EdgeBeamSearchInternal<Hash, Action, Score>.Config(
    max_turn: MAX_TURN, beam_width: BEAM_WIDTH, max_action_size: MAX_ACTION_SIZE,
    return_finished_immediately: true)
  let state = State()
  answer = beam_search.beamSearch(config, state)
  FileHandle.standardError.write(Data("action count: \(answer.count)\n".utf8))
  output(answer)
}

main()
