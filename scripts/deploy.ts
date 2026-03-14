import { ethers, upgrades, network, run } from "hardhat";
import * as fs from "fs";
import * as path from "path";

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log(`\n🚀 Deploying DevCoin to ${network.name} with account: ${deployer.address}`);

  const ContractFactory = await ethers.getContractFactory("DevCoin");

  // Configuration variables
  const tokenBridge_ = deployer.address;
  const initialOwner = deployer.address;
  const recipient = deployer.address;
  const treasuryWallet_ = deployer.address; 
  const maxWalletAmount_ = ethers.parseUnits("20000000000", 18);

  console.log("Deploying proxy...");
  const instance = await upgrades.deployProxy(ContractFactory, [
    tokenBridge_, 
    initialOwner, 
    recipient,
    treasuryWallet_,
    maxWalletAmount_
  ]);
  
  await instance.waitForDeployment();
  const proxyAddress = await instance.getAddress();
  
  // 1. Get Transaction Hash & Implementation Address
  const txHash = instance.deploymentTransaction()?.hash;
  const implAddress = await upgrades.erc1967.getImplementationAddress(proxyAddress);

  console.log(`\n✅ Deployment Successful!`);
  console.log(`🔗 Transaction Hash: ${txHash}`);
  console.log(`🛡️  Proxy Contract: ${proxyAddress}`);
  console.log(`📄 Implementation Contract: ${implAddress}`);

  // 2. Save Addresses to JSON
  const deployData = {
    network: network.name,
    proxyAddress,
    implementationAddress: implAddress,
    deployer: deployer.address,
    transactionHash: txHash,
    timestamp: new Date().toISOString()
  };

  const dir = path.join(__dirname, "../deployments");
  if (!fs.existsSync(dir)) fs.mkdirSync(dir);
  
  const deployFilePath = path.join(dir, `${network.name}_addresses.json`);
  fs.writeFileSync(deployFilePath, JSON.stringify(deployData, null, 2));
  console.log(`\n💾 Addresses saved to: deployments/${network.name}_addresses.json`);

  // 3. Export ABI
  const artifactPath = path.join(__dirname, "../artifacts/contracts/DevCoin.sol/DevCoin.json");
  const exportDir = path.join(__dirname, "../exports");
  if (!fs.existsSync(exportDir)) fs.mkdirSync(exportDir);

  if (fs.existsSync(artifactPath)) {
    const artifact = JSON.parse(fs.readFileSync(artifactPath, "utf8"));
    const abiFilePath = path.join(exportDir, "DevCoin_ABI.json");
    fs.writeFileSync(abiFilePath, JSON.stringify(artifact.abi, null, 2));
    console.log(`📦 ABI exported to: exports/DevCoin_ABI.json`);
  }

  // 4. Auto-Verify on Etherscan
  // We only verify on testnets/mainnet, not local Hardhat networks
  if (network.name !== "hardhat" && network.name !== "localhost") {
    console.log("\n⏳ Waiting for 5 block confirmations before verifying (so Etherscan can index it)...");
    
    // Wait for blocks to process
    await instance.deploymentTransaction()?.wait(5);

    console.log("🔍 Starting Etherscan verification...");
    try {
      // The upgrades plugin automatically handles verifying both the Proxy and Implementation!
      await run("verify:verify", {
        address: proxyAddress,
      });
      console.log("✅ Verification successful! Your code is now public on Etherscan.");
    } catch (error: any) {
      if (error.message.toLowerCase().includes("already verified")) {
        console.log("✅ Contract is already verified!");
      } else {
        console.error("❌ Verification failed:", error);
      }
    }
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});