The files in `upstream` come from [online-go/score-estimator](https://github.com/online-go/score-estimator/tree/87c8f916e4a492c67cad5aa3ea82e335900ab436). See [OGSScoreEstimator-LICENSE.txt](../WeiqiCore/Resources/OGSScoreEstimator-LICENSE.txt) for the MIT license. The native build uses the same C entry point as the browser build.

The Weiqi build uses thread-local grid dimensions and initializes the ko fields before the first board copy.
