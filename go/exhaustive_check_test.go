package core

import "testing"

// Exhaustive check of FullAdder against the arithmetic specification s + 3c = a + b + cin
func TestFullAdderExhaustive(t *testing.T) {
	trits := []Trit{NegOne, Zero, PosOne}
	bad := 0
	for _, a := range trits {
		for _, b := range trits {
			for _, c := range trits {
				s, co := FullAdder(a, b, c)
				x := a.ToInt() + b.ToInt() + c.ToInt()
				if s.ToInt()+3*co.ToInt() != x {
					bad++
					t.Logf("WRONG a=%v b=%v c=%v -> s=%v co=%v (s+3co=%d, expected %d)", a, b, c, s, co, s.ToInt()+3*co.ToInt(), x)
				}
			}
		}
	}
	t.Logf("FullAdder: %d of 27 cases violate s + 3*c = a + b + cin", bad)
}

// Compare Go TernaryXOR with the Verilog fn_xor semantics (identical -> 0, {+1,-1} -> -1, else +1)
func TestXORvsVerilog(t *testing.T) {
	trits := []Trit{NegOne, Zero, PosOne}
	diff := 0
	for _, a := range trits {
		for _, b := range trits {
			var hw Trit
			switch {
			case a == b:
				hw = Zero
			case (a == PosOne && b == NegOne) || (a == NegOne && b == PosOne):
				hw = NegOne
			default:
				hw = PosOne
			}
			if sw := TernaryXOR(a, b); sw != hw {
				diff++
				t.Logf("XOR mismatch a=%v b=%v: Go=%v Verilog=%v", a, b, sw, hw)
			}
		}
	}
	t.Logf("XOR: %d of 9 cases differ between Go and Verilog", diff)
}
