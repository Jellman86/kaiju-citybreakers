--!strict

-- The longest flight on the server (FlightBook): who has it, and what the next one reads.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/flight_book.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local attributes = {} :: { [string]: any }
local Book = luau.load(fs.readFile("src/shared/FlightBook.luau"), {
	debugName = "FlightBook",
	environment = {
		game = {
			GetService = function(): any
				return {
					GetAttribute = function(_: any, name: string): any
						return attributes[name]
					end,
					SetAttribute = function(_: any, name: string, value: any)
						attributes[name] = value
					end,
				}
			end,
		},
	} :: { [string]: any },
})() :: any

local JOE, ANN = 11, 22

assert(Book.Get() == nil and Book.Words(nil, 0, JOE, 300) == "", "nobody has flown yet")
Book.Claim("Joe", JOE, Book.Least - 1)
assert(Book.Get() == nil, "that was only a bump")

-- On the way up to it, as the server measures.
Book.Claim("Joe", JOE, 200)
Book.Claim("Joe", JOE, 402)
Book.Claim("Joe", JOE, 390)
assert(Book.Get().metres == 402 and Book.Get().name == "Joe")
assert(Book.Words(Book.Get(), 0, JOE, 402) == "NEW SERVER BEST!")
assert(Book.Words(Book.Get(), 402, JOE, 200) == "SERVER BEST: 402m, JOE")

-- Somebody else: a shorter one, as far, and further, before and after the server has said so.
Book.Claim("Ann", ANN, 402)
assert(Book.Get().userId == JOE, "as far is not further")
assert(Book.Words(Book.Get(), 402, ANN, 315) == "SERVER BEST: 402m, JOE")
assert(Book.Words(Book.Get(), 402, ANN, 410) == "", "it does not know yet")
Book.Claim("Ann", ANN, 410)
assert(Book.Words(Book.Get(), 402, ANN, 410) == "NEW SERVER BEST!")
assert(Book.Words(Book.Get(), 402, JOE, 120) == "SERVER BEST: 410m, ANN")

print("flight_book: 10 passed, 0 failed")
