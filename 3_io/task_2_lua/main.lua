local function read_file(path)
    local file = assert(io.open(path, "rb"))
    local content = file:read("*a")
    file:close()
    return content
end

assert(#arg == 2, "Usage: lua main.lua document.txt notes.tsv")
local text = read_file(arg[1])
local length = assert(utf8.len(text), "Document must be UTF-8")
local notes = {}

local function valid(first, last)
    return first and last and first >= 1 and first <= last and last <= length
end

local function fragment(first, last)
    local a = utf8.offset(text, first)
    local b = last == length and #text + 1 or utf8.offset(text, last + 1)
    return text:sub(a, b - 1)
end

local function save()
    local file = assert(io.open(arg[2], "w"))
    for _, note in ipairs(notes) do
        file:write(note.first, "\t", note.last, "\t", note.label, "\n")
    end
    file:close()
end

local stored = io.open(arg[2], "r")
if stored then
    for line in stored:lines() do
        local first, last, label = line:match("^(%d+)\t(%d+)\t(.*)$")
        first, last = tonumber(first), tonumber(last)
        assert(valid(first, last), "Invalid saved note")
        notes[#notes + 1] = {first = first, last = last, label = label}
    end
    stored:close()
end

local function show()
    local position = 1
    for line in (text .. "\n"):gmatch("(.-)\n") do
        if position > length then break end
        local size = utf8.len(line)
        if size == 0 then
            print(string.format("%d | (empty line)", position))
        else
            print(string.format("%d-%d | %s", position, position + size - 1, line))
        end
        position = position + size + 1
    end
end

print("Commands: show, add FIRST LAST, list, save, quit")
show()
while true do
    io.write("> ")
    io.flush()
    local command = io.read("*l")
    if not command or command == "quit" then
        save()
        break
    elseif command == "show" then
        show()
    elseif command == "list" then
        for i, note in ipairs(notes) do
            print(string.format("%d. [%d-%d] %s | %s", i, note.first, note.last,
                fragment(note.first, note.last):gsub("\n", "\\n"), note.label))
        end
    elseif command == "save" then
        save()
        print("Saved")
    else
        local first, last = command:match("^add%s+(%d+)%s+(%d+)$")
        first, last = tonumber(first), tonumber(last)
        if valid(first, last) then
            print("Fragment: " .. fragment(first, last))
            io.write("Note: ")
            io.flush()
            local label = io.read("*l")
            if label then
                notes[#notes + 1] = {first = first, last = last, label = label}
                save()
                print("Saved")
            end
        else
            print("Unknown command or invalid positions")
        end
    end
end
