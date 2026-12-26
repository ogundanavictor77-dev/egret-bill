// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, Actor} from "@goodbuild/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface PaymentObserver { function onFixturePayment() external; }

contract CallbackDollar is ERC20 {
    PaymentObserver private observer;
    uint256 public callbacks;

    constructor() ERC20("Test Dollar", "TEST") {}
    function mint(address to, uint256 amount) external { _mint(to, amount); }
    function observe(PaymentObserver next) external { observer = next; }

    function _update(address from, address to, uint256 amount) internal override {
        super._update(from, to, amount);
        PaymentObserver next = observer;
        if (address(next) != address(0)) {
            delete observer;
            ++callbacks;
            next.onFixturePayment();
        }
    }
}

import {EgretBille3ce} from "../EgretBille3ce.sol";

contract EgretBille3ceTest is Test, PaymentObserver {
    CallbackDollar private gd;
    EgretBille3ce private app;
    Actor private guest;
    Actor private another;
    bool private nestedBlocked;

    function setUp() public {
        gd = new CallbackDollar();
        app = new EgretBille3ce(gd, address(this));
        guest = newActor();
        another = newActor();
        gd.mint(address(this), 10000 ether);
        gd.mint(address(guest), 10000 ether);
        gd.approve(address(app), 10000 ether);
        guest.exec(address(app), abi.encodeCall(app.startBill, ("Dinner")));
        guest.exec(address(app), abi.encodeCall(app.addItem, (1, "Suya", 100 ether, 2)));
    }

    function testExploitUnauthorizedCall() public {
        expectRevert(another, address(app), abi.encodeCall(app.addItem, (1, "Extra", 5 ether, 1)), "only the payer adds items");
        uint256[] memory three = new uint256[](1);
        three[0] = 3;
        expectRevert(another, address(app), abi.encodeCall(app.payMine, (1, three, 150 ether)), "nobody pays for parts that aren't there");
    }

    function testExploitReentrancy() public {
        gd.observe(this);
        uint256[] memory one = new uint256[](1);
        one[0] = 1;
        app.payMine(1, one, 50 ether);
        assertEq(gd.callbacks(), 1, "ERC20 observer ran during payment");
        assertTrue(nestedBlocked, "the nested operation was blocked");
        assertEq(app.settled(), 50 ether, "paid once");
        assertEq(gd.balanceOf(address(guest)), 10050 ether, "straight to the person who paid");
    }

    function onFixturePayment() external {
        require(msg.sender == address(gd));
        try app.payMine(1, new uint256[](1), 0) {} catch { nestedBlocked = true; }
    }

    function testOwnerIsTheWalletPassedIn() public {
        assertEq(app.publisher(), address(this), "the wallet passed in is the publisher");
    }

    
}
