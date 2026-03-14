import { HardhatUserConfig } from "hardhat/config";
import "@nomicfoundation/hardhat-toolbox";
import "@openzeppelin/hardhat-upgrades";
import * as dotenv from "dotenv";

// Load environment variables from the .env file
dotenv.config();

const config: HardhatUserConfig = {
  solidity: {
    version: "0.8.27",
    settings: {
      evmVersion: 'cancun',
      optimizer: {
        enabled: true,
      },
    },
  },
  networks: {
    sepolia: {
      // Your Alchemy RPC URL
      url: "https://eth-sepolia.g.alchemy.com/v2/kxkAQVXXaioAIl-tpxW1z",
      // Safely load the private key from the .env file
      accounts: process.env.PRIVATE_KEY ? [process.env.PRIVATE_KEY] : [],
    },
  },
  etherscan: {
    // Optional: Useful if you want to verify your code on Etherscan later
    apiKey: process.env.ETHERSCAN_API_KEY,
  }
};

export default config;