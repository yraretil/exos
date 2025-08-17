// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "../mocks/MockERC20.sol";

/**
 * @title StaticAToken
 * @notice ERC4626-like vault wrapping aTokens with simulated yield
 */
contract StaticAToken is MockERC20 {
    address public immutable asset; // underlying aToken
    address public owner;
    uint256 public pricePerShare = 1e18; // starts at 1:1, grows with yield

    event Deposit(address indexed caller, address indexed owner, uint256 assets, uint256 shares);
    event Withdraw(address indexed caller, address indexed receiver, address indexed owner, uint256 assets, uint256 shares);
    event Accrue(uint256 basisPoints, uint256 newPricePerShare);

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner");
        _;
    }

    constructor(address _asset, string memory _name, string memory _symbol) 
        MockERC20(_name, _symbol) {
        asset = _asset;
        owner = msg.sender;
    }

    /**
     * @notice Get total assets under management
     */
    function totalAssets() public view returns (uint256) {
        return MockERC20(asset).balanceOf(address(this));
    }

    /**
     * @notice Convert assets to shares
     */
    function convertToShares(uint256 assets) public view returns (uint256) {
        uint256 supply = totalSupply;
        return supply == 0 ? assets : (assets * supply) / totalAssets();
    }

    /**
     * @notice Convert shares to assets
     */
    function convertToAssets(uint256 shares) public view returns (uint256) {
        uint256 supply = totalSupply;
        if (supply == 0) return shares;
        // Use pricePerShare to account for accrued yield
        return (shares * pricePerShare) / 1e18;
    }

    /**
     * @notice Preview deposit amount
     */
    function previewDeposit(uint256 assets) external view returns (uint256) {
        return convertToShares(assets);
    }

    /**
     * @notice Preview withdraw amount
     */
    function previewWithdraw(uint256 assets) external view returns (uint256) {
        return convertToShares(assets);
    }

    /**
     * @notice Preview redeem amount
     */
    function previewRedeem(uint256 shares) external view returns (uint256) {
        return convertToAssets(shares);
    }

    /**
     * @notice Deposit assets and receive shares
     */
    function deposit(uint256 assets, address receiver) external returns (uint256 shares) {
        require(assets > 0, "Cannot deposit 0");
        
        shares = convertToShares(assets);
        
        // Transfer aTokens from caller
        MockERC20(asset).transferFrom(msg.sender, address(this), assets);
        
        // Mint shares to receiver
        totalSupply += shares;
        balanceOf[receiver] += shares;
        emit Transfer(address(0), receiver, shares);
        
        emit Deposit(msg.sender, receiver, assets, shares);
    }

    /**
     * @notice Mint shares for assets
     */
    function mint(uint256 shares, address receiver) external returns (uint256 assets) {
        assets = convertToAssets(shares);
        
        // Transfer aTokens from caller
        MockERC20(asset).transferFrom(msg.sender, address(this), assets);
        
        // Mint shares to receiver
        totalSupply += shares;
        balanceOf[receiver] += shares;
        emit Transfer(address(0), receiver, shares);
        
        emit Deposit(msg.sender, receiver, assets, shares);
    }

    /**
     * @notice Withdraw assets by burning shares
     */
    function withdraw(uint256 assets, address receiver, address owner_) external returns (uint256 shares) {
        shares = convertToShares(assets);
        
        if (msg.sender != owner_) {
            uint256 allowed = allowance[owner_][msg.sender];
            require(allowed >= shares, "Insufficient allowance");
            allowance[owner_][msg.sender] = allowed - shares;
        }
        
        // Burn shares from owner
        require(balanceOf[owner_] >= shares, "Insufficient balance");
        balanceOf[owner_] -= shares;
        totalSupply -= shares;
        emit Transfer(owner_, address(0), shares);
        
        // Transfer assets to receiver
        MockERC20(asset).transfer(receiver, assets);
        
        emit Withdraw(msg.sender, receiver, owner_, assets, shares);
    }

    /**
     * @notice Redeem shares for assets
     */
    function redeem(uint256 shares, address receiver, address owner_) external returns (uint256 assets) {
        if (msg.sender != owner_) {
            uint256 allowed = allowance[owner_][msg.sender];
            require(allowed >= shares, "Insufficient allowance");
            allowance[owner_][msg.sender] = allowed - shares;
        }
        
        assets = convertToAssets(shares);
        
        // Burn shares from owner
        require(balanceOf[owner_] >= shares, "Insufficient balance");
        balanceOf[owner_] -= shares;
        totalSupply -= shares;
        emit Transfer(owner_, address(0), shares);
        
        // Transfer assets to receiver
        MockERC20(asset).transfer(receiver, assets);
        
        emit Withdraw(msg.sender, receiver, owner_, assets, shares);
    }

    /**
     * @notice Simulate yield accrual (testing only)
     * @param basisPoints Yield in basis points (e.g., 500 = 5%)
     */
    function accrue(uint256 basisPoints) external onlyOwner {
        pricePerShare = pricePerShare * (10000 + basisPoints) / 10000;
        emit Accrue(basisPoints, pricePerShare);
    }

    /**
     * @notice Max deposit amount
     */
    function maxDeposit(address) external pure returns (uint256) {
        return type(uint256).max;
    }

    /**
     * @notice Max mint amount
     */
    function maxMint(address) external pure returns (uint256) {
        return type(uint256).max;
    }

    /**
     * @notice Max withdraw amount
     */
    function maxWithdraw(address owner_) external view returns (uint256) {
        return convertToAssets(balanceOf[owner_]);
    }

    /**
     * @notice Max redeem amount
     */
    function maxRedeem(address owner_) external view returns (uint256) {
        return balanceOf[owner_];
    }
}
