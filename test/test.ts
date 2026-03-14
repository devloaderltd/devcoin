import { expect } from "chai";
import { ethers, upgrades } from "hardhat";

describe("DevCoin", function () {
  let instance: any;
  let deployer: any, owner: any, recipient: any, treasury: any, user1: any, user2: any;
  let maxWalletAmount: bigint;

  beforeEach(async function () {
    [deployer, owner, recipient, treasury, user1, user2] = await ethers.getSigners();
    
    // Max Wallet: 20 Billion
    maxWalletAmount = ethers.parseUnits("20000000000", 18);
    
    const ContractFactory = await ethers.getContractFactory("DevCoin");
    
    instance = await upgrades.deployProxy(ContractFactory, [
      deployer.address, // tokenBridge
      owner.address,    // initialOwner
      recipient.address, // recipient
      treasury.address,  // treasuryWallet
      maxWalletAmount    // maxWalletAmount
    ]);
    
    await instance.waitForDeployment();
  });

  it("Should have the correct name and symbol", async function () {
    expect(await instance.name()).to.equal("Dev Coin");
    expect(await instance.symbol()).to.equal("DVC");
  });

  it("Should apply a 2% tax on standard transfers", async function () {
    // Mint tokens to user1 to bypass initial Sepolia check in constructor
    const transferAmount = ethers.parseUnits("1000", 18);
    await instance.connect(owner).mint(user1.address, transferAmount);

    // user1 sends 1000 tokens to user2
    await instance.connect(user1).transfer(user2.address, transferAmount);

    // 2% of 1000 is 20 tokens. user2 gets 980, treasury gets 20.
    const expectedTax = ethers.parseUnits("20", 18);
    const expectedReceived = ethers.parseUnits("980", 18);

    expect(await instance.balanceOf(user2.address)).to.equal(expectedReceived);
    expect(await instance.balanceOf(treasury.address)).to.equal(expectedTax);
  });

  it("Should block transfers exceeding the Max Wallet limit", async function () {
    const largeAmount = ethers.parseUnits("25000000000", 18); // 25 Billion
    await instance.connect(owner).mint(user1.address, largeAmount);

    await expect(
      instance.connect(user1).transfer(user2.address, largeAmount)
    ).to.be.revertedWithCustomError(instance, "ExceedsMaxWallet");
  });
});