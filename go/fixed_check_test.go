package core

import "testing"

// Proposed fix: carry and sum from the arithmetic definition (s + 3c = a + b + cin)
func fullAdderFixed(a, b, carryIn Trit) (sum, carryOut Trit) {
	x := a.ToInt() + b.ToInt() + carryIn.ToInt() // -3..+3
	s := ((x+1)%3+3)%3 - 1                       // balanced residue in {-1,0,+1}
	return Trit(s), Trit((x - s) / 3)
}

func TestFullAdderFixedExhaustive(t *testing.T) {
	trits := []Trit{NegOne, Zero, PosOne}
	for _, a := range trits {
		for _, b := range trits {
			for _, c := range trits {
				s, co := fullAdderFixed(a, b, c)
				if s.ToInt()+3*co.ToInt() != a.ToInt()+b.ToInt()+c.ToInt() {
					t.Fatalf("fixed adder wrong for %v %v %v", a, b, c)
				}
				if s < -1 || s > 1 || co < -1 || co > 1 {
					t.Fatalf("out of range")
				}
			}
		}
	}
}
