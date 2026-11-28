// lut4_only.v -- techmap LUT1/LUT2/LUT3 to LUT4 (unused inputs tied low).
// Workaround: nextpnr-himbaechel-gowin has no timing arcs for LUT1-3 cells and silently
// drops every path through them; as LUT4 cells they are timed like any other LUT.
module \LUT1 (output F, input I0);
    parameter [1:0] INIT = 2'h0;
    LUT4 #(.INIT({8{INIT}})) _TECHMAP_REPLACE_ (.F(F), .I0(I0), .I1(1'b0), .I2(1'b0), .I3(1'b0));
endmodule
module \LUT2 (output F, input I0, I1);
    parameter [3:0] INIT = 4'h0;
    LUT4 #(.INIT({4{INIT}})) _TECHMAP_REPLACE_ (.F(F), .I0(I0), .I1(I1), .I2(1'b0), .I3(1'b0));
endmodule
module \LUT3 (output F, input I0, I1, I2);
    parameter [7:0] INIT = 8'h0;
    LUT4 #(.INIT({2{INIT}})) _TECHMAP_REPLACE_ (.F(F), .I0(I0), .I1(I1), .I2(I2), .I3(1'b0));
endmodule
