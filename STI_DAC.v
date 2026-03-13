module STI_DAC(clk ,reset, load, pi_data, pi_length, pi_fill, pi_msb, pi_low, pi_end,
	       so_data, so_valid,
	       oem_finish, oem_dataout, oem_addr,
	       odd1_wr, odd2_wr, odd3_wr, odd4_wr, even1_wr, even2_wr, even3_wr, even4_wr);

	input	clk, reset;
	input	load, pi_msb, pi_low, pi_end; 
	input	[15:0]	pi_data;
	input	[1:0]	pi_length;
	input	pi_fill;
	output	so_data, so_valid;

	output  oem_finish, odd1_wr, odd2_wr, odd3_wr, odd4_wr, even1_wr, even2_wr, even3_wr, even4_wr;
	output [4:0] oem_addr;
	output [7:0] oem_dataout;

	//==============================================================================

	wire [3:0] cs;             
	wire [4:0] counter_so;
	wire [8:0] counter_sram;   

	//==============================================================================

	FSM u_FSM (
		.clk(clk),
		.reset(reset),
		.load(load),
		.pi_length(pi_length),
		.cs(cs),
		.counter_so(counter_so),
		.pi_end(pi_end),
		.counter_sram(counter_sram),
		.so_valid(so_valid)
	);
			
	STI u_STI(
		.clk(clk),
		.reset(reset),
		.cs(cs),
		.pi_data(pi_data),
		.pi_length(pi_length),
		.pi_fill(pi_fill),
		.pi_low(pi_low),
		.pi_msb(pi_msb),
		.so_data(so_data),
		.so_valid(so_valid)
	);

	DAC u_DAC(
		.clk(clk),
		.reset(reset),
		.cs(cs),
		.so_valid(so_valid),
		.so_data(so_data),
		.oem_finish(oem_finish),
		.oem_dataout(oem_dataout),
		.oem_addr(oem_addr),
		.odd1_wr(odd1_wr),
		.odd2_wr(odd2_wr),
		.odd3_wr(odd3_wr),
		.odd4_wr(odd4_wr),
		.even1_wr(even1_wr),
		.even2_wr(even2_wr),
		.even3_wr(even3_wr),
		.even4_wr(even4_wr),
		.counter_sram(counter_sram)
	);

endmodule

	//==============================================================================	

module FSM(clk, reset, load, pi_length, cs, counter_so, pi_end, counter_sram, so_valid);

	input clk, reset, load, pi_end, so_valid;
	input [1:0] pi_length;
	input [8:0] counter_sram;
	
	output reg [3:0] cs;
	output reg [4:0] counter_so;
	
	reg [3:0] ns;
	
	wire fill_zero;

	// FSM parameter
	localparam IDLE = 4'd0;
	localparam Classification = 4'd1;
	localparam CF_8bits = 4'd2;
	localparam CF_16bits = 4'd3;
	localparam CF_24bits = 4'd4;
	localparam CF_32bits = 4'd5;
	localparam Transmit8bits = 4'd6;
	localparam Transmit16bits = 4'd7;
	localparam Transmit24bits = 4'd8;
	localparam Transmit32bits = 4'd9;
	localparam Zero_Padding = 4'd10;
	localparam Finish = 4'd11;
	
	assign fill_zero = ((pi_end == 1) && (so_valid == 0) && (counter_sram < 9'd256)) ? 1'd1 : 1'd0;

	always @(posedge clk) begin
		if (reset) begin
			cs <= 5'd0;
		end
		else begin
			cs <= ns;
		end
	end

	always @(*) begin
		case(cs)
			IDLE : begin
				if (load) begin
					ns = Classification;
				end
				else if (fill_zero) begin
					ns = Zero_Padding;
				end
				else if (counter_sram == 9'd256) begin
					ns = Finish;
				end
				else begin
					ns = IDLE;
				end
			end
			Classification : begin
				case (pi_length)
					2'b00 : ns = CF_8bits;
					2'b01 : ns = CF_16bits;
					2'b10 : ns = CF_24bits;
					2'b11 : ns = CF_32bits;
					default : ns = IDLE;
				endcase
			end

			CF_8bits : ns = Transmit8bits;
			CF_16bits : ns = Transmit16bits;
			CF_24bits : ns = Transmit24bits;
			CF_32bits : ns = Transmit32bits;

			Transmit8bits : ns = (counter_so == 5'd7) ? IDLE : Transmit8bits;
			Transmit16bits : ns = (counter_so == 5'd15) ? IDLE : Transmit16bits;
			Transmit24bits : ns = (counter_so == 5'd23) ? IDLE : Transmit24bits;
			Transmit32bits : ns = (counter_so == 5'd31) ? IDLE : Transmit32bits;
			
			Zero_Padding : ns = (counter_sram == 9'd256) ? Finish : Zero_Padding;
			
			Finish : ns = Finish;
			

			default : ns = IDLE;
		endcase
	end
	
	always @(posedge clk) begin // counter_series output
		if (reset) begin
			counter_so <= 5'd0;
		end
		else begin
			if (so_valid) begin
				counter_so <= counter_so + 5'd1;
			end
			else begin
				counter_so <= (cs == IDLE) ? 5'd0 : counter_so;
			end
		end
	end

endmodule

module STI(clk, reset, cs, pi_data, pi_length, pi_fill, pi_low, pi_msb, so_data, so_valid);
	
	input clk, reset, pi_fill, pi_low, pi_msb;
	input [3:0] cs;
	input [15:0] pi_data;
	input [1:0] pi_length;
	output reg so_data, so_valid;

	reg [7:0] out_8bits; 
	reg [15:0] out_16bits;
	reg [23:0] out_24bits;
	reg [31:0] out_32bits;

	// STI parameter
	localparam IDLE = 4'd0;
	localparam Classification = 4'd1;
	localparam CF_8bits = 4'd2;
	localparam CF_16bits = 4'd3;
	localparam CF_24bits = 4'd4;
	localparam CF_32bits = 4'd5;
	localparam Transmit8bits = 4'd6;
	localparam Transmit16bits = 4'd7;
	localparam Transmit24bits = 4'd8;
	localparam Transmit32bits = 4'd9;
	localparam Zero_Padding = 4'd10;
	localparam Finish = 4'd11;
	
	always @(posedge clk) begin // 8bits
		if (reset) begin
			out_8bits <= 8'd0;
		end
		else begin
			case (cs)
				CF_8bits : out_8bits <= (pi_low) ? (pi_data[15:8]) : (pi_data[7:0]);
				Transmit8bits : out_8bits <= (pi_msb) ? (out_8bits << 1) : (out_8bits >> 1);
			endcase
		end
	end

	always @(posedge clk) begin // 16bits
		if (reset) begin
			out_16bits <= 16'd0;
		end
		else begin
			case (cs)
				CF_16bits : out_16bits <= pi_data[15:0];
				Transmit16bits : out_16bits <= (pi_msb) ? (out_16bits << 1) : (out_16bits >> 1);
			endcase
		end
	end

	always @(posedge clk) begin // 24bits
		if (reset) begin
			out_24bits <= 24'd0;
		end
		else begin
			case (cs)
				CF_24bits : out_24bits <= (pi_fill) ? {pi_data, 8'd0} : {8'd0, pi_data};
				Transmit24bits : out_24bits <= (pi_msb) ? (out_24bits << 1) : (out_24bits >> 1); 
			endcase
		end
	end

	always @(posedge clk) begin // 32bits
		if (reset) begin
			out_32bits <= 32'd0;
		end
		else begin
			case (cs)
				CF_32bits : out_32bits <= (pi_fill) ? {pi_data, 16'd0} : {16'd0, pi_data};
				Transmit32bits :out_32bits <= (pi_msb) ? (out_32bits << 1) : (out_32bits >> 1);
			endcase
		end
	end
	
	always @(*) begin
		case (cs)
			Transmit8bits : begin
				so_valid = 1'd1;
				so_data = (pi_msb) ? out_8bits[7] : out_8bits[0];
			end
			Transmit16bits : begin
				so_valid = 1'd1;
				so_data = (pi_msb) ? out_16bits[15] : out_16bits[0];
			end
			Transmit24bits : begin
				so_valid = 1'd1;
				so_data = (pi_msb) ? out_24bits[23] : out_24bits[0];
			end
			Transmit32bits : begin
				so_valid = 1'd1;
				so_data = (pi_msb) ? out_32bits[31] : out_32bits[0];
			end
			default : begin
				so_valid = 1'd0;
				so_data = 1'd0;
			end
		endcase
	end

endmodule

module DAC(clk, reset, cs, so_data, so_valid, oem_finish, oem_dataout, oem_addr,
	       odd1_wr, odd2_wr, odd3_wr, odd4_wr, even1_wr, even2_wr, even3_wr, even4_wr, counter_sram);

	input clk, reset, so_data, so_valid;
	input [3:0] cs;

	output  oem_finish, odd1_wr, odd2_wr, odd3_wr, odd4_wr, even1_wr, even2_wr, even3_wr, even4_wr;
	output [4:0] oem_addr;
	output reg [7:0] oem_dataout;

	reg [2:0] counter_dataout; // 計數收到多少個bits的資料(目標是8個bits)
	output reg [8:0] counter_sram; // 每收到完整的8bits資料就 + 1
	reg [6:0] counter_om, counter_em;
	reg data_ready;
	
	wire is_om, is_em;

	// DAC parameter
	localparam IDLE = 4'd0;
	localparam Classification = 4'd1;
	localparam CF_8bits = 4'd2;
	localparam CF_16bits = 4'd3;
	localparam CF_24bits = 4'd4;
	localparam CF_32bits = 4'd5;
	localparam Transmit8bits = 4'd6;
	localparam Transmit16bits = 4'd7;
	localparam Transmit24bits = 4'd8;
	localparam Transmit32bits = 4'd9;
	localparam Zero_Padding = 4'd10;
	localparam Finish = 4'd11;

	always @(posedge clk) begin
		if (reset) begin
			oem_dataout <= 8'd0;
		end 
		else begin
			if (so_valid) begin 
				// 只要有有效資料進來，就直接做左移並吃進 so_data
				oem_dataout <= {oem_dataout[6:0], so_data};
			end 
			else if (cs == Zero_Padding) begin 
				// 遇到補零狀態則清空
				oem_dataout <= 8'd0;
			end
		end
	end

	always @(posedge clk) begin // counter_dataout
		if (reset) begin
			counter_dataout <= 3'd0;
		end
		else begin
			counter_dataout <= (so_valid) ? (counter_dataout + 3'd1) : (3'd0);
		end
	end

	always @(posedge clk) begin // counter_sram
		if (reset) begin
			counter_sram <= 9'd0;
		end
		else begin
			counter_sram <= (data_ready) ? (counter_sram + 9'd1) : counter_sram;
		end
	end
	
	always @(posedge clk) begin // data_ready
		if (reset) begin
			data_ready <= 1'd0;
		end
		else begin
			if (cs == Zero_Padding) begin
				// 💡 修正：強制讓 data_ready Toggle (1 -> 0 -> 1) 來製造 wr 的 Rising Edge
				if (data_ready == 1'b1) begin
					data_ready <= 1'd0; // 強制拉低一拍
				end 
				else begin
					data_ready <= (counter_sram < 9'd256) ? 1'd1 : 1'd0;
				end
			end
			else begin
				data_ready <= (counter_dataout == 3'd7 && so_valid) ? 1'd1 : 1'd0;
			end
		end
	end
	
	always @(posedge clk) begin // counter_om, counter_em
		if (reset) begin
			counter_om <= 7'd0;
			counter_em <= 7'd0;
		end
		else begin
			counter_om <= (data_ready && is_om) ? (counter_om + 7'd1) : counter_om;
			counter_em <= (data_ready && is_em) ? (counter_em + 7'd1) : counter_em;
		end
	end
	
	assign is_om = ~(counter_sram[3] ^ counter_sram[0]);
	assign is_em = (counter_sram[3] ^ counter_sram[0]);
	
	assign oem_addr = (is_om) ? counter_om[4:0] : counter_em[4:0];
	
	assign odd1_wr = (data_ready && is_om && (counter_om[6:5] == 2'b00)) ? 1'b1 : 1'b0;
	assign odd2_wr = (data_ready && is_om && (counter_om[6:5] == 2'b01)) ? 1'b1 : 1'b0;
	assign odd3_wr = (data_ready && is_om && (counter_om[6:5] == 2'b10)) ? 1'b1 : 1'b0;
	assign odd4_wr = (data_ready && is_om && (counter_om[6:5] == 2'b11)) ? 1'b1 : 1'b0;
	
	assign even1_wr = (data_ready && is_em && (counter_em[6:5] == 2'b00)) ? 1'b1 : 1'b0;
	assign even2_wr = (data_ready && is_em && (counter_em[6:5] == 2'b01)) ? 1'b1 : 1'b0;
	assign even3_wr = (data_ready && is_em && (counter_em[6:5] == 2'b10)) ? 1'b1 : 1'b0;
	assign even4_wr = (data_ready && is_em && (counter_em[6:5] == 2'b11)) ? 1'b1 : 1'b0;
	
	assign oem_finish = (cs == Finish) ? 1'd1 : 1'd0;
	
	

	
endmodule

