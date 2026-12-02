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

// このファイルは ahc_book_samples の 05_mc/src/03_rule.cpp を、生成AIを用いてSwiftに翻訳したものです。
// 前提とする処理系: AtCoder Swift 6.2.0
// Swift port by narumij and Astra
import AcFoundation

let STRAWBERRY = 1
let WATERMELON = 2
let PUMPKIN = 3
let T = 100
let BACKWARD = 0
let RIGHT = 1
let FORWARD = 2
let LEFT = 3
let dirs: [Character] = ["B", "R", "F", "L"]

nonisolated(unsafe) var f = [Int](repeating: 0, count: T)  // 各ターンで追加されるキャンディの種類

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

// ターンごとの固定ルールで方向を決めて出力する
func ruleBase() {
  for t in 0..<T {
    var p = 0
    p = Int.stdin
    var dir = 0
    if t == T - 1 {
      // 最後のターンはnext_candyが存在しない
      // かつ、どの方向に傾けても同じ結果
      dir = FORWARD
    } else {
      let candy = f[t]
      let next_candy = f[t + 1]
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
    output(dir)
  }
}

func main() {
  input()
  ruleBase()
}

main()
