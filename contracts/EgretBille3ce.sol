// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

error AlreadySetUp();
error NotForThisWallet();
error CheckTheDetails();
error NotOpenRightNow();
error AlreadyDone();
error NothingToCollect();

abstract contract StudioApp is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;

    IERC20 public immutable gd;
    /// The person this app belongs to: their own wallet, passed in, because GoodBuild's daily contract deploys it.
    address public publisher;
    /// G$ this app holds for people. Never more than its balance.
    uint256 public held;

    event MoneyIn(address indexed from, uint256 amount);
    event MoneyOut(address indexed to, uint256 amount);

    constructor(IERC20 gd_, address publisher_) {
        gd = gd_;
        if (publisher_ != address(0)) _start(publisher_);
    }

    /// Runs only while a pointer to the master is being created: a contract has no code until its creation ends.
    function setUp(address publisher_) external {
        if (address(this).code.length != 0 || publisher_ == address(0)) revert AlreadySetUp();
        _start(publisher_);
    }

    function _start(address publisher_) private {
        publisher = publisher_;
        _begin();
    }

    function _begin() internal virtual {}

    modifier onlyPublisher() {
        if (_msgSender() != publisher) revert NotForThisWallet();
        _;
    }

    function _take(uint256 amount) internal {
        if (amount == 0) revert CheckTheDetails();
        held += amount;
        emit MoneyIn(_msgSender(), amount);
        gd.safeTransferFrom(_msgSender(), address(this), amount);
    }

    function _give(address to, uint256 amount) internal {
        if (amount == 0) return;
        held -= amount;
        emit MoneyOut(to, amount);
        gd.safeTransfer(to, amount);
    }

    function _words(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 96) revert CheckTheDetails();
    }

    /// Longer writing: a page, a pitch, a message.
    function _long(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 280) revert CheckTheDetails();
    }

    /// Which records a page holds, newest first: the place after its newest one, and how many it has.
    function _page(uint256 count, uint256 back, uint256 size) internal pure returns (uint256 top, uint256 shown) {
        top = back > count / size ? 0 : count - back * size;
        shown = _min(top, size);
    }

    function _pages(uint256 count, uint256 size) internal pure returns (uint256) { return count == 0 ? 1 : (count + size - 1) / size; }

    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

contract EgretBille3ce is StudioApp {
    constructor(IERC20 gd_, address publisher_) StudioApp(gd_, publisher_) {}

    error SomeoneGotThereFirst();
    error BillChanged();

    struct Item { string name; uint256 price; uint256 parts; uint256 paid; }
    struct Bill { uint256 id; address host; string name; uint256 total; uint256 paid; uint256 payers; Item[] items; }
    struct Payment { address who; uint256 amount; uint256 at; }
    struct Look { uint256 time; uint256 pages; uint256 bills; uint256 settled; Bill bill; Payment[] payments; Bill[] earlier; }

    uint256 public settled;
    uint256 private count;
    mapping(uint256 => Bill) private bills;
    mapping(uint256 => Payment[]) private payments;

    function startBill(string calldata name) external {
        _words(name);
        ++count;
        (bills[count].id, bills[count].host, bills[count].name) = (count, _msgSender(), name);
    }

    /// The price must split evenly, so the parts always add up to the item.
    function addItem(uint256 id, string calldata name, uint256 price, uint256 parts) external {
        if (id == 0 || id > count || bills[id].host != _msgSender()) revert NotForThisWallet();
        if (price == 0 || parts == 0 || parts > 20 || bills[id].items.length == 20) revert CheckTheDetails();
        _words(name);
        uint256 even = (price + parts - 1) / parts * parts;
        bills[id].items.push(Item(name, even, parts, 0));
        bills[id].total += even;
    }

    /// counts says how many parts of each item this person is paying for.
    function payMine(uint256 id, uint256[] calldata counts, uint256 amount) external nonReentrant {
        if (id == 0 || id > count || counts.length > bills[id].items.length) revert BillChanged();
        Bill storage bill = bills[id];
        if (bill.host == _msgSender()) revert NotForThisWallet();
        uint256 due;
        for (uint256 i; i < counts.length; ++i) {
            if (counts[i] == 0) continue;
            Item storage item = bill.items[i];
            if (counts[i] > item.parts - item.paid) revert SomeoneGotThereFirst();
            item.paid += counts[i];
            due += item.price / item.parts * counts[i];
        }
        if (due != amount) revert BillChanged();
        bill.paid += due;
        ++bill.payers;
        settled += due;
        payments[id].push(Payment(_msgSender(), due, block.timestamp));
        _take(due);
        _give(bill.host, due);
    }

    function look(address, uint256 pick) external view returns (Look memory v) {
        v.time = block.timestamp;
        v.bills = count;
        v.settled = settled;
        if (count == 0) return v;
        // pick is a bill's number. 0 is the newest.
        uint256 at = pick == 0 || pick > count ? count : pick;
        v.pages = count;
        v.bill = bills[at];
        v.payments = payments[at];
        v.earlier = new Bill[](_min(at - 1, 6));
        for (uint256 i; i < v.earlier.length; ++i) v.earlier[i] = bills[at - 1 - i];
    }
}
