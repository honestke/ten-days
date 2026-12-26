-- The keypad and terminal entry box. The server checks every answer.
local Ui = require(script.Parent.Ui)

local InputPanel = {}

function InputPanel.start(gui, submit)
	local panel = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(320, 200),
		BackgroundColor3 = Ui.Ink,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 8,
	}, gui)
	Ui.new("UIStroke", { Color = Ui.Dim, Thickness = 1 }, panel)
	local title = Ui.label(panel, {
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.new(1, -32, 0, 28),
		TextSize = 22,
		ZIndex = 9,
	})
	local entry = Ui.new("TextBox", {
		Position = UDim2.fromOffset(16, 56),
		Size = UDim2.new(1, -32, 0, 52),
		BackgroundColor3 = Color3.fromRGB(28, 32, 30),
		BorderSizePixel = 0,
		TextColor3 = Ui.Good,
		PlaceholderColor3 = Ui.Dim,
		Font = Enum.Font.Code,
		TextSize = 28,
		ClearTextOnFocus = false,
		Text = "",
		ZIndex = 9,
	}, panel)

	local function button(text, x)
		return Ui.new("TextButton", {
			Position = UDim2.new(x, x == 0 and 16 or 6, 0, 132),
			Size = UDim2.new(0.5, -22, 0, 48),
			BackgroundColor3 = Color3.fromRGB(48, 50, 50),
			BorderSizePixel = 0,
			TextColor3 = Ui.Paper,
			Font = Enum.Font.SpecialElite,
			TextSize = 20,
			Text = text,
			-- Frees the mouse, which first person otherwise locks.
			Modal = true,
			ZIndex = 9,
		}, panel)
	end
	local enter = button("Enter", 0)
	local cancel = button("Step away", 0.5)

	local function hide()
		panel.Visible = false
		entry:ReleaseFocus()
	end
	local function send()
		local text = string.sub(entry.Text, 1, 16)
		if panel.Visible and text ~= "" then
			hide()
			submit(text)
		end
	end

	enter.Activated:Connect(send)
	cancel.Activated:Connect(hide)
	entry.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			send()
		end
	end)

	return function(fx)
		title.Text = fx.title
		entry.PlaceholderText = fx.hint
		entry.Text = ""
		panel.Visible = true
		-- Wait a moment so the key that opened the panel is not typed into it.
		task.wait(0.1)
		entry:CaptureFocus()
	end
end

return InputPanel
