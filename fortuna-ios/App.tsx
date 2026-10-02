import React from 'react';
import { StyleSheet, SafeAreaView, StatusBar } from 'react-native';
import { BenchmarkScreen } from './screens/BenchmarkScreen';

export default function App() {
  return (
    <>
      <StatusBar barStyle="dark-content" backgroundColor="#ffffff" translucent={false} />
      <SafeAreaView style={styles.container}>
        <BenchmarkScreen />
      </SafeAreaView>
    </>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: '#ffffff',
  },
});
